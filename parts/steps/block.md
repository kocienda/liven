# Step 6: Block

**The question:** does the whole read as the thing?

**You read:** this page, of `parts/<part>.md` its head, sections 2, 3, 5 and 6 and "Sent back", the aim folio's picture and `parts/tools.md`.

**You write:** the part's large forms in the working tree, uncommitted; a judge script, its sheets and each pass's record in `scratch/<part>/`; section 6 of the baton. Then you stop for the user.

**First line of your reply:** "Block, `<part>`. I stop when the block-in has passed a cold look, for your look."

**Do not start** unless section 5 carries the user's approval, with its date. A muscle or skin part of a mapped region does not start until the map carries the user's approval of the skeleton look.

**Take the model file first:** `parts/tools.md`, "The model", "One building step at a time". If another part holds it, stop.

## Before the first pass

1. **Make what section 5 says must change first:** an engine change with its tests (`./check-tests`, `./check-looks`), or an earlier part mended and its own gate green. If that proves larger than section 5 said, stop and say so.
2. **Run the standing gate** (`just skin`) and keep its output, so that what this step breaks can be told from what was broken.
3. **Cut the folio's views out** of its picture, one file a view, into `scratch/<part>/aim/`.
4. **Write the judge script,** `scratch/<part>/judge.sh <pass>`. It draws one sheet, always the same: a row a view, every view of section 2, and in each row the model, the folio's drawing and the photograph from `scratch/<part>/pairs/`, at one size and crop. It takes no list of views and cannot draw fewer. Beside it, it always draws a second picture, `under.png`: the model at three-quarters and in profile with the part's skin off (`parts/tools.md`, "The layers"), next to the folio's layers window. And a third, `alone.png`: the model by itself at three-quarters and from the front, with no drawing, no photograph and no label, for the captionless look of Refine and Vary. The model is drawn on what it sits on, with its neighbors showing. It writes `scratch/<part>/out/<pass>/judge.png`.
5. **Write the reading of the proportions:** each row of section 3 read on the model's stills as it was read on the photographs, printed beside its range. By formula from the model's own points where the file gives them, else by the grid.
6. **Draw the sheet once before any pass,** as the pass `start`: it is what the first pass is compared with.

## A pass

1. Say in one sentence what the pass does. Passes go down the construction in its order, which is inside out: first each piece of bone, cartilage and muscle the stack says is to be built, one a pass, read by you on `under.png` against the folio's layers and held by `liven measure` to no crossing with what it sits on; then the skin's first line, alone; then the skin's other large forms, one each. Skin is never laid over a piece that is not there yet. No opening, no edge, no crease, no join: those are Refine's. The person only.
   **Each thing a mover carries is built as a part of its own from the start,** at rest, with the param that will drive it at its rest value and the pivot or track section 5 names. Nothing is rigged here; but a form that will move is never built into a surface that stays.
2. Copy the model's file to `scratch/<part>/passes/<pass>.before.toml`, then make the change.
3. Draw the sheet and read it yourself, whole. Read the proportions. A proportion out of its range is mended before anything else is done.
4. **Ask a paired look** (`parts/tools.md`, "A cold look") of the last kept sheet and this one. The pass is kept only if it picks this one; otherwise the change is taken out. A pass that builds an inner piece has no look: it is kept if the piece stands where the folio's layers draw it and the numbers hold.
5. **Give a kept skin sheet a cold look,** for what the next pass takes up: "Read the picture at `<path>`. Each row is one view: a flat-toned 3D model of a `<part>`, a rough maquette of the aim, and a photograph of a real one. The model is blocked in: it has no fine detail and no openings yet, and the parts around it may not be built. Judge only its large shape. Shown cold, does the model's `<part>` have the shape of a real `<part>` in every row? Answer yes or no on the first line, then list what is wrong, the most basic thing first, naming the row."
6. Write one line for the pass in section 6: what it did, the paired look's answer, kept or taken out, and for a kept one the cold look's first fault.
7. Go on to the next pass. Do not stop to report, and do not start on detail.

**After three passes in a row taken out,** stop guessing: find the cause by measuring, and write it down. Look first at `under.png`: a skin that reads wrong over a piece that is wrong is mended in the piece. If the cause is the construction, send the baton back to Design.

## The check

- Every piece of the stack is built, and every line of the construction that makes a large form.
- Every part a mover carries is a part of its own, in place at rest.
- A cold look says yes on the whole sheet.
- Every proportion lies in its range.
- `./check-looks` is unchanged with the part's switch at its default.

## Stop, for the user

Fill section 6 and its closing lines, delete this part's line from `scratch/building.txt`, and set the state to `Block, for the user`. Give the sheet's path and one sentence. Never show a sheet a cold look refused. On faults: write them in section 6, take the model file again and go back to passes. On approval: write the date and set the state to `Refine`.

## Cannot do it

If the construction cannot give the shape, write one line under "Sent back" to Design, with what was measured, and stop. The user is told why, not shown the picture to approve.

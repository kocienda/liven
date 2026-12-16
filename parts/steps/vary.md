# Step 8: Vary

**The question:** does it hold across its range, moving, on each creature?

**You read:** this page, of `parts/<part>.md` its head, sections 3, 5, 7 and 8 and "Sent back", the aim folio's picture (its range, motion and creatures windows are the targets) and `parts/tools.md`.

**You write:** the part's params and rig in the working tree, uncommitted; sheets in `scratch/<part>/out/`; section 8 of the baton. Then you stop for the user.

**First line of your reply:** "Vary, `<part>`. I stop at the finished part, for your look."

**Do not start** unless section 7 ends with two cold looks that answered yes and a captionless look that named the part.

**Take the model file first:** `parts/tools.md`, "The model", "One building step at a time". If another part holds it, stop.

## Do this, in order

1. **The range sheet.** One script that draws the person at each measure's low and high end, alone, from the front and at three-quarters, each beside the plain one, with the folio's range window and the ends' photographs. Every setting is also a row of the measure file: no crossing, no fold past its bound, nothing showing through, at any end.

2. **Mend what breaks at an end** in the line of the construction that carries that measure. A range is narrowed only where the photographs show real ones do not go there, and never to hide a break.

3. **Two measures at once.** The pairs most likely to fight, such as broadest with shortest, are drawn and measured together.

4. **The motions.** Each mover of section 5 is driven by its one param, through its muscle to the part it carries, and by nothing else: no second param that fixes the skin up at the far end. Draw each at rest, half way and full, from two views, beside the photographs of `scratch/<part>/motions/` and the folio's motion window. Read section 3's motion row on the model at full: it lies in the range the photographs gave. The numbers hold at each. Then the movers that act together in life are driven together and drawn once.
   What the skin fails to do at full (it does not bunch, a crease is missing, it stretches flat) is mended as section 5 says such things are made, a form rising with the mover's param, by passes as in Refine. If the motion cannot be made by the mover as designed, the baton goes back to Design; a motion is not faked by moving the skin alone.

5. **The creatures.** For each one whose skull and frame are built: set it by its measures alone, and draw it from the view of its photograph, beside that photograph and the folio's drawing of it. One whose base is not built is written as "waits on" it, and is not faked on the person's skull.

6. **Cold looks,** a fresh agent each. The range: "Each picture is a 3D model of a `<part>`, set differently. Does each look like a real `<part>`, and do they differ as their labels say? Yes or no first, then what is wrong." Each motion: "Each row is a 3D model of a `<part>` at rest, half way and fully moved, beside photographs of a real one doing the same. Does the model move as the real one does? Yes or no first, then what is wrong." Each creature: "A 3D model of a `<creature>`'s `<part>` beside a drawing and a photograph. Does the model's look like a real one? Yes or no first, then what is wrong." A "no" is mended by passes as in Refine, each kept or taken out by a paired look, each with its row in section 8.

7. **The person's sheet again.** Run Block's judge script and Refine's last cold look once more on the plain person: nothing done here may have moved it. Then **the captionless look** (`parts/tools.md`, "A cold look"), a fresh agent each: the plain person's `alone.png`, and the same picture of each creature that is built. Each must be named as the real thing on the real creature; one that is not goes back to passes.

8. **Fill section 8:** the measures with their limits, the motions' rows, the sheets' paths, each cold look as given, the creatures' rows. Then the closing line.

## The check

- Every measure holds at both ends, by the numbers and by a cold look.
- Every motion is driven by its mover alone, holds at rest, half and full by the numbers, reaches its measured range and passes its cold look.
- Every creature is set by measures alone and passes its cold look, or waits on a named base.
- The plain person still passes, and it and every built creature are named in a captionless look. The standing gate is green, and `./check-looks` is unchanged with every new param at its default.

## Stop, for the user

Delete this part's line from `scratch/building.txt` and set the state to `Vary, for the user`. Give the paths of the person's sheet, the range sheet, the motion sheet and each creature's, and one sentence. Never show a sheet a cold look refused. On faults: write them in section 8, take the model file again and go back to passes. On approval: write the date and set the state to `Close`.

## Cannot do it

A creature that cannot be reached by settings, or an end that cannot be made to hold, is one line under "Sent back" to Design; an engine change or an earlier part is named there. No special case is written. Then stop.

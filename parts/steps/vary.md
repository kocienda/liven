# Step 8: Vary

**The question:** does it hold across its range, moving, on each creature?

**You read:** this page, `parts/<part>.md` and the aim folio: its range, motion and creatures panels are the targets.

**You write:** the part's params and rig in the working tree, uncommitted; the range sheet and each creature's sheet in `scratch/<part>/out/`; section 8 of the baton. Then you stop for the user.

**First line of your reply:** "Vary, `<part>`. I stop at the finished part, for your look."

**Do not start** unless section 7's last row is a cold look that answered yes.

## Do this, in order

1. **The range sheet.** One script that draws the person at each measure's low and high end, alone, from the front and at three-quarters, beside the folio's range panel and the photographs of the ends. Every setting is also read by `liven measure`: no crossing, no fold past its bound, nothing showing through, at any end.

2. **Mend what breaks at an end** by changing the construction's line that carries that measure, never by narrowing the range to hide it. A range is narrowed only where the photographs show real ones do not go there.

3. **The motion.** What the folio's motion panel says moves is rigged to what moves it, and drawn at rest, half way and full, from two views. The same numbers hold at each.

4. **The creatures.** For each one whose skull and frame exist: set it by its measures alone, draw it beside its photograph and the folio's drawing of it. A creature whose base is not built is written as "waits on" it, and is not faked.

5. **Cold looks.** One fresh agent on the range sheet ("each should look like a real `<part>`, and differ as the labels say"), one on the motion sheet, one on each creature's sheet beside its own photograph. Each answers yes or no and names what is wrong. A "no" is mended, by passes as in Refine.

6. **A creature that cannot be reached by settings** sends the baton back to Design. No special case is written for it.

7. **Fill section 8**: the measures and their limits, the rig, the sheets' paths, each cold look, the creatures' rows. Then the closing line.

## The check

- Every measure holds at both ends by the numbers and by a cold look.
- The motion holds at rest, half and full.
- Every creature is set by measures alone and passes its cold look, or waits on a named base.
- `./check-looks` is unchanged with every new param at its default.

## Stop, for the user

Set the baton's state to `Vary, for the user`. Give the paths of the person's sheet, the range sheet, the motion sheet and the creatures' sheets, and one sentence. Never show a sheet a cold look refused. On faults, mend and return to this stop. On approval, write the date and set the state to `Close`.

## Cannot do it

One line under "Sent back", to Design, or naming the engine change or the earlier part. Then stop.

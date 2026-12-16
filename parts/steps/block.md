# Step 6: Block

**The question:** does the whole read as the thing?

**You read:** this page, `parts/<part>.md` and the aim folio.

**You write:** the part in large forms in the working tree, uncommitted; a judge script and its sheets in `scratch/<part>/`; section 6 of the baton. Then you stop for the user.

**First line of your reply:** "Block, `<part>`. I stop when the block-in has passed a cold look, for your look."

**Do not start** unless section 5 carries the user's approval. Any engine change or earlier part that section 5 says must change is made first.

## Do this, in order

1. **Write the judge script first**, `scratch/<part>/judge.sh <name>`. It draws one sheet, always the same: every view, and for each view the model, the folio's drawing of that view and the photograph from `scratch/<part>/pairs/`, side by side at one size and crop. It takes no list of views. It prints each proportion of section 3 as read on the model, beside its range.

2. **Build the first lines of the construction only**: the large forms, the whole part. No opening, no edge, no crease, no join. The person only.

3. **Draw the sheet and read it yourself, whole.** Then the proportions. A proportion out of its range is mended before anything else.

4. **Give it a cold look.** Start one fresh agent with only this: "Read the picture at `<path>`. In each group, one picture is a flat-toned 3D model of a `<part>`, one a drawing of the aim, one a photograph of a real one, from the same view. The model is blocked in: it has no fine detail yet, and the parts around it may not be built. Judge only its large shape. Shown cold, does the model's `<part>` have the shape of a real `<part>`? Answer yes or no on the first line, then list what is wrong, the most basic thing first, naming the view."

5. **On "no", mend the first fault named and go again**: a new name, a new sheet, a fresh agent. A pass is kept only if that fault shrank or went; otherwise it is taken out. Do not stop between passes and do not start on detail.

6. **After three passes that do not move the first fault, stop guessing.** Find the cause by measuring. If the cause is the construction, send the baton back to Design.

7. **Fill section 6**: the sheet's path, the proportions against their ranges, the cold look's answer. Then the two closing lines.

## The check

- The cold look says yes, on the whole sheet, front and three-quarter views among them.
- Every proportion lies in its range.
- `./check-looks` is unchanged with the part's switch at its default.

## Stop, for the user

Set the baton's state to `Block, for the user`. Give the sheet's path and one sentence. Never show a sheet the cold look refused. On faults, mend and return to this stop. On approval, write the date and set the state to `Refine`.

## Cannot do it

If the construction cannot give the shape, write one line under "Sent back" to Design, with what was measured, and stop.

# Step 4: Visualize

**The question:** what exactly are we aiming to make?

**You read:** this page, of `parts/<part>.md` its head, sections 1 to 3 and "Sent back", section 3's contour files, `docs/folios.md` whole, and `parts/tools.md` ("The model", "Drawing it", "The maquette", "A cold look").

**You write:** the maquette and the aim folio in `notebooks/<part>/`, and section 4 of the baton. Then you stop for the user.

**First line of your reply:** "Visualize, `<part>`. I stop at the maquette's sheet, for your look."

**Do not start** if section 3 is empty, has no contours, or the baton's state is not `Visualize`: a section with no contours goes back to Measure.

## What the aim is

A quick look the user can say yes or no to, not a finished thing. It is **a maquette**: a rough model of the part in depth, made here in an hour or two from section 3's contours and numbers, and the folio that shows it. One object seen through four cameras, so its views agree, and its measures are params under the model's own names, so the range, the motions and the creatures are settings of it and not new drawings. `parts/tools.md`, "The maquette", says what it is made of and where it lives.

It is rough on purpose: the large forms of section 2 and nothing finer, no pores, no rim's thickness, no fine crease. It is not the model. It is never built in the model's file and never drawn from the part as the model has it, which may be wrong; Design chooses the real construction afresh, and may read the maquette for what worked.

The folio's windows, the same for every part:

- **The views:** stills of the maquette from the front, three-quarter, profile and below, the large forms named by callouts.
- **The range and the creatures:** the maquette at the ends of section 2, and at each creature's measures where it can reach them; a creature it cannot reach is said so, with why, and not faked.
- **The motion:** the maquette at rest and with each mover at full, to section 3's numbers, the mover an arrow from its fixed end to what it pulls.
- **The layers, the sections, the seat and the measures:** flat drawings over a still. These are diagrams. They are held to being correct, each piece of section 1 where it lies and each measure spelled as the file spells it, and are not asked to look real.

One sheet where every window still reads, else two, the views on the first.

## Do this, in order

1. **Build the profile and the front first, and nothing else.** Fit the maquette's sections to those two contours. Draw both beside their photographs and look yourself.
2. **Read section 3 on those two stills,** each proportion as it was ruled on the photographs, by the grid. Correct the maquette until each lies in its range. Write the values down.
3. **The judge sheet,** `scratch/<part>/out/aim/judge.png`, by a script kept beside it: a row a view, the maquette's still beside the reference photograph at one size and crop. It is drawn for the two views now and for all four later.
4. **Write the list:** eight statements at most, from section 2's large forms, each one a stranger can answer yes or no by looking ("the wing sits behind the tip", "the base is the widest part"). It goes in section 4 and does not change between looks.
5. **Give the two views a cold look** (`parts/tools.md`, "A cold look", the look with a list). Go on only when every statement is yes on both.
6. **A no is mended twice at most.** After a second no to the same statement, stop mending: say in one sentence what in the maquette's construction makes it, change the construction, and only then look again. Two readers who contradict each other are a fault in the list, not the maquette: sharpen the statement.
7. **Then the other two views,** which the maquette already gives; mend what they show, and take the cold look of all four.
8. **Then the settings:** each end of the range, each mover at full, each creature, read against section 3's rows.
9. **Draw the folio:** the stills placed as pictures, the flat windows drawn over them. Number it, index it in `00-index.liven`, draw it with `just notebook <part> <nn>` and clear every `folio:` warning. It carries a dated note, and its state is `open`.
10. **Fill section 4:** the maquette's and the folio's paths, the proportions read, the list with the last cold look's answers as given, and in six lines at most what the aim commits us to: the layers, the forms, the measures, what moves and what pulls it. Then the two closing lines.

## The check

- Every proportion of section 3 reads in range on the maquette's stills, and every motion's row at its mover's full.
- Every statement of the list is yes on all four views, by a fresh agent.
- Every large form of section 2 can be traced, in the layers window, to the piece that makes it, and every mover of section 1 is an arrow in the motion window or is said to be left out.
- `just notebook` prints no `folio:` warning. No file of the model was changed.

## Stop, for the user

Set the baton's state to `Visualize, for the user`. Give the judge sheet and the folio's pictures by path, and one sentence. On faults: write them in section 4, mend the maquette, cold look again, and return to this stop. On approval: write the date in section 4, mark the folio `settled`, and set the state to `Design`. Do not go on to Design.

## Cannot do it

If a view has no contour or no photograph to stand beside, or the maquette cannot be made to the proportions, write one line under "Sent back" to Look or Measure and stop.

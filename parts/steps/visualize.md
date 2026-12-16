# Step 4: Visualize

**The question:** what exactly are we aiming to make?

**You read:** this page, `parts/<part>.md`, `docs/folios.md` whole (it is how a folio is laid out, worded and drawn), and `parts/tools.md` ("A cold look").

**You write:** the aim folio in `notebooks/<part>/`, and section 4 of the baton. Then you stop for the user.

**First line of your reply:** "Visualize, `<part>`. I stop at the folio, for your look."

**Do not start** if section 3 is empty or the baton's state is not `Visualize`.

## What the aim folio is

A drawing of the part as it is to be once modeled, parameterized and rigged: the outer thing a stranger would see, drawn flat in the notebooks' manner as `path` shapes. It is drawn from Look's photographs and to Measure's numbers. It is **not** drawn from the model as it stands, nor traced from it: the model may be wrong, and the folio is what corrects it. No photograph is placed in a folio.

Its windows, the same for every part:

- **The views:** front, three-quarter, profile, from below. The large forms of section 2 outlined, toned so that they read as forms, and named by callouts.
- **The sections:** a few cuts through it, where a view cannot show what the surface does.
- **The range:** the ends of section 2, drawn small beside the plain one.
- **The creatures:** each drawn small beside the person, with the measures that take one to the other.
- **The motion:** what moves, and about what.
- **The seat:** how it meets its neighbors, and what is under it.
- **The measures:** each named measure, written as the file spells it, with an arrow on a drawing showing what it changes.

One sheet where every window still reads at the sheet's size. Otherwise two, the views and sections on the first: a window too small to judge is worse than a second sheet.

## Do this, in order

1. **Look at the folios the notebook already has** (draw them with `just notebook <part>` and read `out/`). A drawing there that already shows a window's subject truly is carried, its shapes copied, not redrawn. One that shows the model as built, or a subject the photographs contradict, is not carried.
2. **Draw the views first,** each with its photograph from `scratch/<part>/pairs/` open beside it. Path data may be written by hand or by a small Swift program kept in `scratch/<part>/tools/`; a program's output is put in with `tugtool file edit` and the program is kept.
3. **Check each view against section 3.** Work each proportion out from the drawing's own points, as it was ruled on the photographs, and correct the drawing until each lies in its range. Write the values down for section 4.
4. **Draw the other windows.** The folio's title is a claim. Words on it are names and short statements; the reasoning stays in the baton. It carries a dated note, and its state is `open`.
5. **Number it and index it:** the next free number in the notebook, and an entry in `00-index.liven`.
6. **Draw it** with `just notebook <part> <nn>`. Clear every `folio:` warning. Read the picture yourself, whole, beside the photographs; mend what is plainly wrong.
7. **Give it a cold look:** "Read the picture at `<path>`. It is a sheet of drawings, not photographs, meant to show a real `<part>` from several views. Judging the drawings as drawings, is each view's `<part>` the shape of a real one? Answer yes or no on the first line, then list what is wrong, the most basic thing first, naming the window." A "no" is mended and looked at again by a fresh agent before the user sees anything.
8. **Fill section 4:** the folio's path, the proportions read on it, the cold look's answer as given, and in five lines at most what the folio commits us to: the forms, the measures, what moves. Then the two closing lines.

## The check

- Every window is drawn, and every proportion of section 3 reads in range on the views.
- `just notebook` prints no `folio:` warning for it. The cold look says yes.
- Nothing of the model was drawn, built or changed.

## Stop, for the user

Set the baton's state to `Visualize, for the user`. Give the folio's picture by path and one sentence. On faults: write them in section 4, mend the folio, cold look again, and return to this stop. On approval: write the date in section 4, mark the folio `settled`, and set the state to `Design`. Do not go on to Design.

## Cannot do it

If a view cannot be drawn from the photographs on hand, or the drawing cannot be made to the proportions, write one line under "Sent back" to Look or Measure and stop.

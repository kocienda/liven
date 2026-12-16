# Step 1: Gather

**The question:** what do we have to work from?

**You read:** this page, `parts/tools.md` ("Where things go", "Photographs and the web"), and `parts/<part>.md` if it exists.

**You write:** section 1 of `parts/<part>.md`, its Appendices, and for a part not studied before, one study note. Then you stop.

**First line of your reply:** "Gather, `<part>`. I stop when section 1 is filled."

## Do this, in order

1. **Start the baton.** If `parts/<part>.md` does not exist, copy `parts/TEMPLATE.md` to it and fill the head: the state (`Gather`), what it sits on, and that the user is next asked at Visualize.

   **If the baton was sent back here,** its last line under "Sent back" names a row. Do only steps 4 and 6 for that row, write under that line what was fetched, and set the state back to the step that sent it.

2. **List what is on record, before anything is sought.** Find every note, folio and scratch folder whose name holds the part's (`find notes notebooks scratch -maxdepth 2 -iname '*<part>*'`), and write one line for each under Appendices: its path and what is in it. A note that records an earlier attempt to build the part is marked as one, with a word on how it ended: Design reads those. Open each note far enough to say what it holds. Count the photographs in each folder by row: the views (front, three-quarter, profile, from below), the ends of the range, each creature.

3. **Say what is absent.** From that list, name the rows with fewer than three usable photographs, and the lines of "what it is made of" that no note on record answers. Only these are sought. A part with a full record ends this step having fetched nothing.

4. **Photographs, for the absent rows.** Fetched to look at and to measure, into `scratch/<part>/photos/<row>/`, with a line each in `manifest.md`: the file, its source's address, its license. Never checked in; deleted when the part closes.
   - **Search the whole web, not one site.** Any photograph may be used to look at and measure; its license does not have to permit reuse, because it is not reused. Use a web image search and take the best pictures wherever they are: clinical and anatomy pages, photography sites, museums, veterinary pages, stock previews. Wikimedia Commons is one source among many and never the default; a `fetch.sh` left in an old scratch folder that queries only Commons is not the way.
   - **Never wait on a site.** One that rate-limits, blocks or stalls is dropped for the next; no retry loop, no wait.
   - **A site whose terms bar this use is not used.** That is the one limit on where a picture comes from.
   - **Nothing of ours goes out.** A search names anatomy and species only. A request's client name is generic, never the project's or the user's. Open what was fetched and throw out what does not show the part plainly.

5. **What it is made of, for the absent lines.** Looked up, never recalled: what is under it, the tissue and its depths, what moves it, where it ends, and the same in brief for each creature. Each fact with its source, in our own words and round numbers; anything unconfirmed marked so. For a part not studied before, the full findings go in one note, `notes/<part>-study.md` (`notes/skin/` for a part of the skin), listed under Appendices.

6. **Fill section 1.** The table of photographs on hand, a row each. "What it is made of", eight lines at most: only what Look, Measure and Design cannot do without. "Not found": what was sought twice and not found, with the best guess taken.

7. **Write the two closing lines.** "Next must know": such as which row's photographs are weak. "Serves the charter by": one line.

## The check

- Every view, each end of the range and each creature has at least three usable photographs, and each folder named exists.
- Every line of "what it is made of" names its source or the note that holds it.
- Everything on record for the part is a line under Appendices.
- Section 1 fits on one screen. Nothing of ours was drawn, built or changed.

## Stop

Set the baton's state to `Look`. Say which files changed, what was fetched and for which row, and what was not found. Do not go on to Look.

## Cannot do it

If the part is not one thing and wants splitting, or it has no base to sit on yet, write one line under "Sent back" and stop.

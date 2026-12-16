# Step 1: Gather

**The question:** what do we have to work from?

**You read:** this page, `parts/tools.md` ("Where things go", "Photographs and the web"), and of `parts/<part>.md`, if it exists, its head, section 1, "Sent back" and the Appendices.

**You write:** section 1 of `parts/<part>.md`, its Appendices, and for a part not studied before, one study note. Then you stop.

**First line of your reply:** "Gather, `<part>`. I stop when section 1 is filled."

## Do this, in order

1. **Start the baton.** If `parts/<part>.md` does not exist, copy `parts/TEMPLATE.md` to it and fill the head: the state (`Gather`), what it sits on, and that the user is next asked at Visualize. Where a map names the part (`grep -l '<part>' parts/*.map.md`), read the map whole: the part's row is its charge. Copy from it what the part sits on, the forms it must give and the joints and motions it owns, and start steps 2 and 5 from those; a mover the map gives the part is a row of the movers here. Every part the row sits on must have passed Block, or this step does not start.

   **If the baton was sent back here,** its last line under "Sent back" names a row of photographs, or the layers or the movers. Do only steps 4 to 6 for what it names, write under that line what was fetched, and set the state back to the step that sent it. Where the line says the baton is catching up with the template, fill only the tables section 1 lacks, redo nothing that is there, and set the state to `Look`.

2. **List what is on record, before anything is sought.** Find every note, folio and scratch folder whose name holds the part's (`find notes notebooks scratch -maxdepth 2 -iname '*<part>*'`), and write one line for each under Appendices: its path and what is in it. A note that records an earlier attempt to build the part is marked as one, with a word on how it ended: Design reads those. Open each note far enough to say what it holds. Count the photographs in each folder by row: the views (front, three-quarter, profile, from below), the ends of the range, each motion at its full end, each creature.

3. **Say what is absent.** From that list, name the rows with fewer than three usable photographs, and the rows of the layers and the movers that no note on record answers. Only these are sought. A part with a full record ends this step having fetched nothing.

4. **Photographs, for the absent rows.** Fetched to look at and to measure with `just imagefind`, as `parts/tools.md`, "Photographs and the web", says, and with nothing else: no `curl`, no script, no `fetch.sh` left in an old scratch folder. Never checked in; deleted when the part closes.
   - **Write the queries first, then run them.** For each absent row, two to four short queries, each a distinct view or subject of that row, in plain anatomical and species words: "nostril from below", "alar base", "dog nose close up". Each run costs about 1.2 cents and no query is run twice, so the list is settled before the first run. A row is given six runs at most; after that it is written under "Not found".
   - **Each run into a folder of its own,** `scratch/<part>/photos/<row>/<run>/`, the run named by a word or two of its query: `just imagefind "<query>" --out scratch/<part>/photos/<row>/<run> --count 20`.
   - **Choose on the sheet.** Read the run's `contact.png`, choose by number the pictures that show the part plainly, at the row's view, sharp and large enough to rule on, then read only their lines of `manifest.md`. Delete the rest at once. Watermarked stock and clinical pictures are as good as any for measuring.
   - **A source that refuses is left.** The tool's report says what was skipped and why; take another query or the other sources, never a way round. A site whose terms bar this use is not used: that is the one limit on where a picture comes from.
   - **The manifest** is the tool's `manifest.md` in each run's folder, with one line added under it for each domain a chosen picture came from: the domain, and that nothing in its terms bars looking and measuring.
   - **Nothing of ours goes out.** A query names anatomy and species only.

5. **What it is made of, from the inside out, for the absent rows.** Looked up, never recalled, each fact with its source, in our own words and round numbers; anything unconfirmed marked so.
   - **The layers:** the bone under it, then the cartilage, then the muscle and fat, then the skin: its depth over each and where it is tied down. For each, the form it makes on the surface. A structure that makes no form a stranger could see and drives no motion is left out: we are making a caricature that moves rightly, not an anatomy.
   - **The movers:** each motion of the part a stranger would notice, the muscle that makes it, its fixed end and what it pulls on, and what the surface does when it pulls (what lifts, what bunches, what flattens, where a crease forms). Six at most; small muscles that act together are one mover. A motion gets a row of photographs too: at rest and at its full end.
   - The same in brief for each creature: a layer or a mover it has and a person has not.
   - For a part not studied before, the full findings go in one note, `notes/<part>-study.md` (`notes/skin/` for a part of the skin), listed under Appendices.

6. **Fill section 1.** The table of photographs on hand, a row each. The layers, inside out, six rows at most, and the movers, six at most: only what Look, Measure and Design cannot do without. "Not found": what was sought twice and not found, with the best guess taken.

7. **Write the two closing lines.** "Next must know": such as which row's photographs are weak. "Serves the charter by": one line.

## The check

- Every view, each end of the range, each motion and each creature has at least three usable photographs, each folder named exists, and each holds the tool's manifest with its line for every domain used. No query was run twice.
- Every row of the layers says the form it makes on the surface; every mover says what it pulls from, what it pulls on and what the surface does. Each names its source or the note that holds it.
- Everything on record for the part is a line under Appendices.
- Section 1 fits on one screen. Nothing of ours was drawn, built or changed.

## Stop

Set the baton's state to `Look`. Say which files changed, what was fetched and for which row, and what was not found. Do not go on to Look.

## Cannot do it

If the part is not one thing and wants splitting, or the map's charge is wrong for it, write one line under "Sent back" naming the map, and stop: the map is mended first (`parts/steps/map.md`, "After approval"). If it has no base to sit on and no map, stop and say the region wants a map: `/part <region> map`.

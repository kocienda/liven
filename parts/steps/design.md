# Step 5: Design

**The question:** how is it made with our engine, on what is already built?

**You read:** this page, `parts/<part>.md`, the aim folio, and the batons (or, where a part has none yet, the readings) of the parts named in "Sits on". For the engine: `docs/liven.md`, the sections on the kinds of surface the design would use.

**You write:** section 5 of the baton, and small trial members in `scratch/<part>/small/`. Then you stop for the user.

**First line of your reply:** "Design, `<part>`. I stop at the construction, for your look."

**Do not start** unless section 4 carries the user's approval of the folio.

## Do this, in order

1. **Read the folio as the target.** The construction is chosen to make the folio's large forms, not to reuse what the model already has. Where the model as it stands has a surface for this part, say whether it is kept, changed or removed, and why.

2. **Write the construction as numbered lines, the large form first.** Each line: what surface, made how (which kind of mesh, written from what), seated on what. Line 1 alone must already give the part's whole shape from the front and at three-quarters. Later lines add forms within it, then openings, edges and joins.

3. **Say how each measure of section 3 is carried**: which line it moves, as a param with its plain value and range.

4. **The creatures.** One line each: how this construction reaches it by measures alone. A form only a creature has is a line of the one construction, turned off for a person. If a creature cannot be reached, the construction is wrong: change it.

5. **Try everything it leans on, now.** For each engine capability a line depends on, and each fact about an earlier part, make a small member in `scratch/<part>/small/` that does just that thing, draw it and measure it. Fill the "leans on" table: shown working, with the member's path, or what must change. Build `liven` first: `swift build -c debug --scratch-path .build/incremental -Xswiftc -O --product liven`.

6. **Where something does not work,** there are three honest answers and no fourth: another construction that needs no such thing; a small engine change, named with its size; or an earlier part reopened, named. A workaround that draws the part some other way is not an answer.

7. **Fill section 5** and its two closing lines.

## The check

- Line 1 gives the whole shape. Every large form of the folio is a line. Every measure is carried by a line.
- Every row of "leans on" is shown working on a member that exists, or names the change it needs.
- Every creature has its line.
- Nothing of the model itself was changed.

## Stop, for the user

Set the baton's state to `Design, for the user`. Say the construction in a few sentences, with the baton's path and what, if anything, must change in the engine or an earlier part. On faults, mend and return to this stop. On approval, write the date and set the state to `Block`. Do not go on to Block.

## Cannot do it

If the folio cannot be built as drawn by any construction found, write one line under "Sent back" to Visualize, saying what cannot be made and why, and stop.

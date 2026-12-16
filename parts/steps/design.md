# Step 5: Design

**The question:** how is it made with our engine, on what is already built?

**You read:** this page, `parts/<part>.md`, the aim folio's picture, `parts/tools.md`, and for each part named in "Sits on" its baton, or where it has none, the last section of its readings (what it found and what it assumes).

**You write:** section 5 of the baton, and small trial members in `scratch/<part>/small/`. Then you stop for the user.

**First line of your reply:** "Design, `<part>`. I stop at the construction, for your look."

**Do not start** unless section 4 carries the user's approval of the folio, with its date.

## Do this, in order

1. **Read what was tried before.** Any appendix that records an earlier attempt at this part: read how it was built and why it failed. Write one line for each failure at the head of section 5, as "Not again". A construction that repeats one is not offered.

2. **Read what stands there now.** Find the part's shapes and formulas in `reels/props/skull.toml` and say in a line each what is kept, what is changed and what is removed. The construction is chosen to make the folio's forms, not to reuse what is there.

3. **Write the construction as numbered lines, the large form first.** Each line: which form of the folio it makes, as what kind of surface, written from what, seated on what. Line 1 alone must give the part's whole shape from the front and at three-quarters. Then the forms within it, then openings, edges and joins. A line that has to say "and then a bump is added" for a named form is a sign the form wants a surface of its own.

4. **Say how each measure of section 3 is carried:** which line it moves, as which param, its plain value and range. A measure the model already has keeps its name.

5. **The creatures.** One line each: how this construction reaches it by measures alone. A form only a creature has is a line of the one construction, turned off for a person. If a creature cannot be reached, change the construction.

6. **Try everything it leans on, now.** For each engine capability a line depends on, and each fact about an earlier part, make a small member in `scratch/<part>/small/` that does just that thing at the size and bend the part needs, draw it and run `liven measure` on it. To find what a kind of surface can do, search `docs/liven.md` for the kind's name; do not read it through. Fill the "leans on" table: shown working, with the member's path and its numbers, or what must change.

7. **Where something does not work, there are three answers and no fourth:** another construction that needs no such thing; an engine change, named, with what it would add and its size; or an earlier part reopened, named, with what is wrong in it. Drawing the part some other way to step round the gap is not an answer.

8. **Fill section 5** and its two closing lines. "Next must know" names the order Block builds the lines in and where the part's switch goes.

## The check

- Every failure on record has its "Not again" line, and no line of the construction repeats one.
- Line 1 gives the whole shape. Every large form of the folio is a line. Every measure is carried by a line.
- Every row of "leans on" is shown working on a member that exists, with numbers, or names the change it needs.
- Every creature has its line.
- Nothing of the model itself was changed.

## Stop, for the user

Set the baton's state to `Design, for the user`. Say the construction in a few plain sentences, give the baton's path, and say first anything that must change in the engine or an earlier part, with its size. On faults: write them in section 5, mend, and return to this stop. On approval: write the date and set the state to `Block`. Do not go on to Block.

## Cannot do it

If no construction found can make the folio as drawn, write one line under "Sent back" to Visualize saying what cannot be made and why, and stop.

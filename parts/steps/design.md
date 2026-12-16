# Step 5: Design

**The question:** how is it made with our engine, on what is already built?

**You read:** this page, of `parts/<part>.md` its head, sections 1 to 4, "Sent back" and the Appendices, the aim folio's picture, `parts/tools.md`, and for each part named in "Sits on" its baton, or where it has none, the last section of its readings (what it found and what it assumes).

**You write:** section 5 of the baton, and small trial members in `scratch/<part>/small/`. Then you stop for the user.

**First line of your reply:** "Design, `<part>`. I stop at the construction, for your look."

**Do not start** unless section 4 carries the user's approval of the folio, with its date.

## Do this, in order

1. **Read what was tried before.** Any appendix that records an earlier attempt at this part: read how it was built and why it failed. Write one line for each failure at the head of section 5, as "Not again". A construction that repeats one is not offered.

2. **Read what stands there now.** Find the part's shapes and formulas in `reels/props/skull.toml` and say in a line each what is kept, what is changed and what is removed. The construction is chosen to make the folio's forms, not to reuse what is there.

3. **Write the stack, inside out.** One row a piece, from the folio's layers window: the bone, then each cartilage and muscle, then the skin. For each, why it is there: the form of section 2 it makes, or the motion of section 3 it drives. A piece that does neither is struck out; a form or a motion with no piece under it means a piece is missing. Say for each whether it stands in the model now or is to be built. This is the caricature: the fewest pieces that give the forms and the motions.

4. **Write the construction as numbered lines, in the stack's order, and within a layer the large form first.** Each line: which piece and which form of the folio it makes, as what kind of surface, written from what, seated on which piece beneath it. The skin's first line alone must give the part's whole shape from the front and at three-quarters, and it gets that shape by lying over the pieces beneath at the skin's depth, not by being drawn to look right over nothing. Then the forms within it, then openings, edges and joins. A line that has to say "and then a bump is added" for a named form is a sign the form wants a piece under it.
   **The skin's kind is a choice of this step.** It may be a lofted mesh, a wrap, a mesh of rings in space landed or cast on the pieces beneath, or a cage, points and faces whose points land on those pieces (`parts/tools.md`, "What the skin may be"). Choose a cage where the skin has a shape a grid of rings cannot take, a hole, an opening that runs into the part, a branch, or where its control points are best seated one by one on the pieces under them; choose a loft or a wrap where the part wants what a cage cannot take yet (art, shells, reliefs, carried regions, locks). Say which and why on the skin's first line, and for a cage how many points and where its crowded points stand.

5. **Write the movers.** One row a motion of section 3: its muscle, a piece of the stack, from its fixed end to what it pulls; what it carries, which is always a part that turns or slides (a cartilage, a bone, a region of skin carried by a part), never a surface worked again in each frame; the param that drives it and its values at rest and full. The skin that goes with a motion is carried by the part that moves, and what bunches or creases is a form that rises with the same param. A muscle shared with a neighbor is one piece, in the part that sits lower, and is named here as leaned on.
   **"Pulls" is not a simulation.** It means what `parts/tools.md`, "The model", says and no more: the mover's one param turns or slides the carried part, the skin follows as a region that part carries, and a bunch or a crease is a relief that rises by the same param. Each row says which of those three it uses and names the part, the region and the relief; over a cage it names the part, the points that go with it (landed on it or given its `shares`) and the points whose `frame.points` read the param. A motion that cannot be made so is an engine change, named in step 9.

6. **Say how each measure of section 3 is carried:** which line it moves, as which param, its plain value and range. A measure the model already has keeps its name.

7. **The creatures.** One line each: how this stack and construction reach it by measures alone. A form only a creature has is a line of the one construction, turned off for a person. If a creature cannot be reached, change the construction.

8. **Try everything it leans on, now.** For each engine capability a line or a mover depends on, and each fact about an earlier part, make a small member in `scratch/<part>/small/` that does just that thing at the size and bend the part needs, draw it and run `liven measure` on it. To find what a kind of surface can do, search `docs/liven.md` for the kind's name; do not read it through. Fill the "leans on" table: shown working, with the member's path and its numbers, or what must change.

9. **Where something does not work, there are three answers and no fourth:** another construction that needs no such thing; an engine change, named, with what it would add and its size; or an earlier part reopened, named, with what is wrong in it. Drawing the part some other way to step round the gap is not an answer.

10. **Fill section 5** and its two closing lines. "Next must know" names the order Block builds the lines in and where the part's switch goes.

## The check

- Every failure on record has its "Not again" line, and no line of the construction repeats one.
- Every piece of the stack makes a form or drives a motion, and says which. Every large form of the folio is a line, seated on a piece. Every measure is carried by a line.
- Every motion has a mover, and every mover carries a part that turns or slides. Each has been tried on a small member at rest and at full.
- Every row of "leans on" is shown working on a member that exists, with numbers, or names the change it needs.
- Every creature has its line.
- Nothing of the model itself was changed.

## Stop, for the user

Set the baton's state to `Design, for the user`. Say the construction in a few plain sentences, give the baton's path, and say first anything that must change in the engine or an earlier part, with its size. On faults: write them in section 5, mend, and return to this stop. On approval: write the date and set the state to `Block`. Do not go on to Block.

## Cannot do it

If no construction found can make the folio as drawn, write one line under "Sent back" to Visualize saying what cannot be made and why, and stop.

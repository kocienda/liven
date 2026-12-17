# Step 5: Design

**The question:** how is it made with our engine, on what is already built?

**Start, and after every compaction:** `just parts next <part>`.

**You read:** this page; of the baton its head, sections 1 to 4, "Sent back" and the Appendices; the aim folio's picture and the maquette's two spec files; `parts/tools.md`, "The model"; the baton, or the last section of the readings, of each part it sits on.

**You write:** section 5, and small trial members in `scratch/<part>/small/`.

**First line of your reply:** "Design, `<part>`. I stop at the construction, for your look."

## Do this, in order

1. **Not again:** one line for each earlier attempt on record, how it was built and why it failed. A construction that repeats one is not offered.
2. **What stands in the model now:** kept, changed, removed, a line each.
3. **The stack, inside out,** one row a piece: bone, each cartilage and muscle, skin; for each the form of section 2 it makes or the motion it drives. A piece that does neither is struck out; a form or motion with no piece means one is missing.
4. **The construction,** as numbered lines in the stack's order, the large form first within a layer: which piece, which form of the folio, as what kind of surface, written from what, seated on which piece. The skin's first line alone gives the part's whole shape, by lying over the pieces beneath at the skin's depth. The skin's kind (loft, wrap, rings in space, cage) is chosen here, with why; the maquette's cage shows what a cage gave.
5. **The movers,** one row a motion: its muscle, from where to what, the part it carries (which turns or slides), the skin that goes with it, what rises with it, and its one param at rest and full. Nothing is simulated (`parts/tools.md`, "What a muscle pulls means").
6. **The measures:** each of section 3, the line it moves, its param, plain value and range. **The creatures:** one line each, reached by measures alone.
7. **Try everything it leans on, now:** for each engine capability or earlier result, a small member in `scratch/<part>/small/` that does just that at the part's size, drawn and run through `liven measure`. Where one does not work: another construction, a named engine change with its size, or a named earlier part reopened. Never a way round.
8. **Fill section 5** and the closing lines, which give the order Block builds in.

## The gate

`just parts state <part> pass`: section 5 has no blank and no empty row, it names at least one trial member under `scratch/<part>/small/`, and every file it names is there and not empty. It sets the state to `Design, for the user`. Not yet held by a command: that each piece makes a form or drives a motion, and that each thing leaned on was shown at rest and at full.

## Stop, for the user

Say the construction in a few plain sentences, and first anything that must change in the engine or an earlier part. Their answer is `/part <part> approved` or `/part <part> faults: …`.

## Cannot do it

`just parts state <part> back visualize "<what cannot be made, and why>"`.

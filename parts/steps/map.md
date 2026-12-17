# Step 0: Map

Run once for a region, before any of its parts has a baton: the upper body, an arm, a wing.

**The question:** what parts is this region made of, inside out, and in what order are they made?

**You read:** this page, `parts/README.md` ("The method"), `parts/tools.md` ("Where things go", "The model", "Photographs and the web"), and the map or baton of whatever the region joins.

**You write:** `parts/<region>.map.md`, to `parts/MAP-TEMPLATE.md`. Then you stop for the user.

**First line of your reply:** "Map, `<region>`. I stop at the list of parts, for your look."

## Do this, in order

1. **Say what the region is:** where it starts and ends on the body, what a stranger sees it do, where it joins what is already built, and the creatures it must reach.

2. **List what is on record.** Notes, folios, scratch folders and pieces of the model that touch the region (`find notes notebooks scratch parts -maxdepth 2 -iname '*<word>*'` for the region's name and each likely part's). A part of the map that is already built says so.

3. **Look the anatomy up, from the inside out.** Never recalled; each fact with its source, in our own words. Enough to split the region and no more: the bones and how they join; the muscles and cartilages by what they do; the fat and skin where they make a form of their own. Detail belongs to each part's Gather. Twenty photographs at most, of the whole region at rest and in its main motions, fetched with `just collage` into `scratch/<region>/photos/<run>/` as `parts/tools.md` says, three runs at most, to see what a stranger sees.

4. **List the motions** a stranger would notice, ten at most, each with its joint and what the surface is seen to do.

5. **Choose the parts. This is the caricature, made once for the region.**
   - A structure is on the map only if it makes a form a stranger sees or drives one of the motions. Everything else is named once under "Left out, and why".
   - Muscles that act as one and read as one form are one part. A muscle with two jobs a stranger can tell apart may be two.
   - A part is one thing that can be gathered, drawn on one folio and built as one stack: if its folio would need two sheets of views, it is two parts. Twelve parts at most; a region that needs more is two regions, each with its own map, and this step writes the first and names the second.
   - The skin is a part, or one part for each stretch that can be judged alone.

6. **Order them inside out:** every bone part, then the muscle and cartilage parts from the deepest outward, then the skin. A part is never ordered before anything it sits on. Among equals, the one that gives the region's largest form first.

7. **Write each part's charge,** its row: its name as `/part` will take it, its layer, what it sits on, the forms it must give on the surface, the joints it offers or the motions it drives, and what is on record for it. The charge is all its Gather starts from, so anything this step learned that the part needs is in its row or in a note the row names.

8. **Give every joint and every motion one owner.** A joint is offered by the bone parts on its two sides and written once. A motion belongs to the one muscle part that drives it; the parts its skin crosses are named so they know they must follow.

9. **The creatures:** what differs in the region as a whole, and which parts carry it.

## The check

- Every part makes a form or drives a motion and says which. Every motion has one owner; every joint is written once.
- No part is ordered before what it sits on. The first part sits on something built, or on nothing because it is bone.
- Each row can be handed to a session that has read nothing else and tells it what to make.
- The map fits two pages. Nothing was drawn, built or changed.

## Stop, for the user

The map is a subject of its own, `<region>.map`, moved by the tool and never by hand: `just parts next <region>.map` says what its gate still wants, and `just parts state <region>.map pass` moves it to `Map, for the user` once the gate passes, which reads the map's tables (one to twelve parts in a layer each, bone first and skin last, none sitting on a part made after it, a joint, one to ten motions each driven by a muscle or cartilage part of the map, no blank left). Give the list of parts in order, one line each, what was left out, and the map's path. The user answers `/part <region> map approved` or `/part <region> map faults: …`, which their prompt's hook records; on faults, mend the map and pass the gate again. On approval the state is `Skeleton look`: say the first command, `/part <first part>`. Start no part.

## After approval: the map is kept true

- **A part's step that finds the split wrong** (a part wants dividing, a missing piece, a motion with the wrong owner) sends its baton back with one line and stops. The map is mended, with a dated line under "Changed since approval"; a change that adds, removes or reorders parts is the user's to approve.
- **The skeleton look,** when every bone part has passed Block: draw them together, on what the region joins, from the front, three-quarters, profile and behind, beside photographs or plates of a real skeleton, and give the sheet a cold look ("…does the model's skeleton of the `<region>` have the shape and proportions of a real one?"). A "no" names the part to send back. A "yes" goes to the user: name the sheet on the map's `**Skeleton look,**` line and `just parts state <region>.map pass`, whose gate wants every bone part past Block by its own ledger and the sheet a picture. No part but bone passes Block before this is approved: a part's Block gate refuses while its region's map stands short of `Whole look`.
- **The whole look,** when every part has passed Vary: the region together, at rest from the four views and in each motion of the map at rest, half and full, with the movers that act together driven together; a cold look each; then the user: name both sheets on the map's `**Whole look,**` line and `just parts state <region>.map pass`, whose gate wants every part past Vary by its own ledger. On approval the state is `done`.

## Cannot do it

A region that cannot be split until a neighbor exists (it has nothing to join) says so in one line and stops.

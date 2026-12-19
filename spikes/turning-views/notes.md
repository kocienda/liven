# Turning views

## The question

Can a flat cast member with a few keyed views turn convincingly to any heading?

What would answer it: a hard thing (the cast's laptop) and a soft one (a caricatured head) each turning through every heading, drawn in Neomod's flat enamel parts, reading as one solid thing and never as a 3D render or a card flipping. Part 1 is the laptop. Part 2, Lincoln's head, waits for Part 1 to be seen.

## References

None in round 1.

## Round 1: the laptop

**What was drawn.** `props/laptop-turning.toml`, a copy of the cast's `laptop` with three params: `heading` in degrees, `open` from 0 to 1, and `keyed`, which draws it the starting idea's way for comparison. Three movies:

- `turnaround.liven`: sixteen headings 22.5° apart, open and shut.
- `reel.liven`: the reel. Twice round at a steady pace, once round with Neomod's jaunt, the lid shuts, once round shut, the lid opens. Rendered to `out/reel/turning-laptop.mp4`, with three strips beside it.
- `compare.liven`: the starting idea beside the scheme, both turning once. Rendered to `out/reel/keyed-beside-turned.mp4`.

**The scheme that worked: two views, turned.** Each point of each part is written once with three numbers: where it stands seen from the front (across and up) and where it stands seen from the side (toward us or away). The heading turns every point about the vertical, which is the front view weighed by the heading's cosine and the side view by its sine, and each part's outline is built again through its turned points in each frame (`frame.through`). A plate narrows as it turns edge-on and parts slide past one another with no view between the two written. Nothing was added to the engine.

**The starting idea, tested.** Views keyed every 45° with each point tweened straight to the next key draw the same picture at each key and a wrong one between: a point that should travel an arc travels its chord, so halfway between two keys the whole laptop is about 8% narrower and it speeds up and slows down at each key. `compare.liven` shows it. More keys shrink the fault and never remove it, and every key is every point written again. Tweening by cosine and sine removes it with two views, so the improvement to the starting idea is the weights, not more views. A third keyed view is then only for a part that should not turn rigidly, which the laptop has none of.

**What makes it a solid and not a card.** A flat plate vanishes edge-on, which is the card flip. So a slab is three things: its far face in the shade tone, an edge strip on each side of its outline in the shade tone too, and its near face over them in the lit tone. The far face shows round the near one as the thickness, which is Neomod's "side or under plate" of rule 4, and no part changes tone as it turns. The only thing the heading decides beside the points is which of the lid's two faces is the near one, read off the outline as drawn: clockwise is toward us. That sets the two faces' `frame.z` and `frame.color`, and shows the screen or the boss with its face.

**What did not work, and was changed.**

- Hiding a slab's back faces and drawing its edges as their own toned faces, one shape a face: it read as a low-poly render, and each edge poked past the face's rounded corners.
- Rounding a turned plate's corners with `joins`: the round is cut in the picture's plane, so it stays a circle while the plate narrows. A corner's round is written as five points of the outline in the plate's own plane, and narrows with it.
- A perspective of 0.0011 a px of depth: the lid warped as it turned. 0.0005 keeps the base a little wider toward us, as the cast's laptop is, and reads flat.

**What is not right yet.**

- The glint is paint on the glass and turns with it. A shine should answer the light and stay at the upper left.
- The lid's panel shadow on the base is the look's 6 px straight down at every heading. It reads, and it says nothing of the turn.
- The copy has no `screen` slot, no `closed` pose and no `type` gesture, and no small form. `open` stands in for `closed`.
- At heading 0 it is not the cast's laptop point for point: the base's top is a true rectangle seen from 22° above, where the cast's is a trapezoid drawn by hand.

**What it costs to author.** For a thing of flat slabs: one outline a slab in its own plane (12 points for a rounded rectangle, written as one formula), each flat detail four points, a depth for each, and the hinge. The laptop is about 60 lines of `bingo` and 12 shape entries, 36 shapes drawn, 2.7 ms a warm frame at 1080p. No view was drawn twice. The front view's numbers came straight from the cast's file; the side view added a thickness, a depth and a hinge.

**The answer so far.** Yes for a hard thing of flat parts, and the keyed views reduce to two. Not yet shown for a round or soft thing, where an outline is not the turn of its points: a head's silhouette at three-quarter is no blend of its front and profile points. That is Part 2's question, and where a third keyed view is expected to earn its place.

**Not checked.** The videos were rendered and not watched: the judgment above is from stills and strips, including nine consecutive frames through edge-on. No test or look was run, since nothing outside this folder changed.

## Faked

- **Art on a turned plate.** The screen's glint and the keyboard are each four points written in depth. Flat art that already exists, a movie's content in the `screen` slot or a face on a head, cannot be laid on a turned plate: a group takes `frame.at`, `scale`, `skew` and `tilt`, so the affine from a plate's three turned corners would have to be taken apart into those by hand. The engine would want a group placed by three points, its content carried by the affine they give.
- **A slab.** Far face, edge strips and near face are written out for each slab, 3 entries and 4 formulas. The engine could offer a slab as one shape: an outline, a thickness and two tones.

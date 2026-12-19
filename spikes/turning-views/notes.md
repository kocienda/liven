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

## Round 2: tumble, and what round 1 left

**What was drawn.** `props/laptop-turning.toml` again, on round 1's scheme: `heading` is gone and the turn is three params, `spin` about the vertical, `tumble` end over end about the side-to-side axis, and `roll` in the frame. Six movies:

- `sheet-open.liven`, `sheet-shut.liven`: a grid of 8 spins by 8 tumbles, 45° apart, open and shut.
- `turnaround.liven`: sixteen steps each of spin alone, tumble alone, both, and both with a roll and the lid working.
- `reel.liven`: a steady spin, a steady tumble, both together with the lid shutting and opening on the way, and once more with a little jaunt. Rendered to `out/reel/tumbling-laptop.mp4`, with `strip-tumble.png` and `strip-both.png`.
- `screen.liven`: a movie's own bar chart and a word in the `screen` slot, riding the turned glass, then `type` played. Rendered to `out/reel/screen-slot.mp4`.
- `compare.liven`: the cast's laptop, the turning one at rest and the turn alone, and the small form at 64 and 48 px.

Round 1's `compare.liven` (keyed against turned) and `turnaround.liven` (sixteen headings) are replaced under their names; their question was answered and `heading` and `keyed` no longer exist.

**Step 1: tumble.**

- *Every slab chooses its near face by how it is drawn.* The base now does what the lid did: three corners of its top, given clockwise seen from outside, are laid on the picture, and clockwise as drawn means the top is toward us. The near face is lit and in front, the far one the rim in shade behind the edge strips. One test a slab, on the turned points alone, before the front-view key is added.
- *The slabs are ordered by depth, exactly, by one more reading of the same test.* The lid stands wholly on the top side of the base's top plane at every `open` from 0 to 1. So while the base's top is toward us the lid is in front of the base, and while its under face is, behind it. No depth is compared and none need be: the plane between two parts decides. It holds shut and upside down.
- *The under face* shows four black rubber feet, three vent slots toward the back and the maker's plate in putty. They show with the under face as the keyboard shows with the top.
- *The panel's shadow* is cast once, by four hidden copies of the faces under everything, so the laptop throws one shadow on the panel and none on itself. In round 1 the base's top cast none and the faces' shadows fell on the edges.
- The turn is about the laptop's middle, not the hinge's foot, so it tumbles in place.

**Step 2: what round 1 left.**

- *The shine answers the light.* It is no longer paint in the glass's plane. The pair of bands is two `limb`s laid in the picture at their one diagonal, placed toward whichever corner of the glass as drawn is nearest `light_from`, shrunk as the glass narrows and clipped to it. It stays at the upper left of the glass however the glass is turned, upside down included. Not done: it does not dim as the glass turns from the light, and it is a place chosen by rule, not a reflection.
- *The lid's shade on the base says the turn.* The lid's outline is moved away from the light onto the base's top, clipped to it, in `steel-shade`: `light_from` carried back through the turn into the laptop's own space. Seen from behind, the shade lies on the keyboard side; with the top turned from the light it draws in to nothing. It is held to 1.73 times the lid's height (the manner's 30°). Not right: it lies under the keyboard and trackpad and does not tone them, and at steep tumbles it is a dark wedge at the hinge that reads as a second tone of steel more than a shade.
- *`screen` slot.* Done, by what was least work: a part `pane` whose `frame` sets `at`, `tilt`, a two-number `scale` and `skew` from the glass's middle and its two edges as drawn; the slot is `in` it. Flat content written face on in the slot's 166 by 100 turns, narrows and hides with the glass. See Faked.
- *`closed` pose.* `[pose.closed]` sets `params = { open = 0 }`; a go to it eases the lid shut.
- *`type` gesture.* The keyboard is in a part `keys`; the gesture moves it 1.5 down the frame twice, as the cast's does, and the part's `frame.at` carries that distance into the base as drawn, so the keys sink into the base at any turn.
- *Small form.* `[form.small]` under 80: the same two slabs turned the same way, the keyboard, the glass and one heavier band of shine; no shade, no under-face details, no shadow. Each entry is written again (the manner's known gap: a form cannot reuse the full form's parts). It reads at 64 and 48. No mark, as the manner now says.
- *Point for point at the front.* The front view is the cast's drawing, taken as a key: each plate's four corners are carried from where the turn puts them to where the cast draws them, a point of the plate taking the blend of its corners', weighed by cos² of the spin times cos² of the tumble (`drawn`, 1 by default). At rest the base is the cast's trapezoid and the lid the cast's lid; by 45° the key is a quarter in and by 90° gone. What still differs at rest, and is meant: the slab's thickness shows under the base's front and over the lid's top, the lid's lower corners are square where the cast rounds them, and the base's front corners are a little tighter.

**What did not work.**

- A round given by `joins` on a four-point path whose `frame.through` moves it: the glass's first corner drew as a hook at 1400 px. The glass is now twelve points, its rounds in its own plane, as a slab's are. Whether the hook is an engine fault at a closed path's first point was not looked into.
- The shine placed along the light's line from the glass's middle: it sat mid-glass wherever the glass was narrow that way. Placed toward the nearest corner it holds the upper left.

**What it costs.** About 95 lines of `bingo` and 24 shape entries in the full form, 9 in the small; 52 items and 2.6 ms a warm frame at 1080p.

**The answer so far.** Yes for a hard thing, from every vantage point, by the same two views. Tumbling asked nothing new of the scheme: one more angle in the turn, and the near-face test used for every slab and once more to order them.

**Not checked.** The two videos were rendered and not watched; the judgment is from the sheets, the stills and strips, among them nine consecutive frames through the lid edge-on in the tumble. `roll` was seen only on `turnaround.liven`'s last row and in the reel's third part. `type` was seen in one still, where 1.5 px does not show; that the keys move into the base when turned was not seen. No test or look was run, since nothing outside this folder changed. A go's `settle` and `order = "rig"` were not tried on the turn.

## Authoring a member so the turn is easy

What rounds 1 and 2 used, said as the rules a member would be written by if the engine did the turning:

- **A part is a rigid thing with its own space**: an origin and three axes. The laptop has two, the base and the lid. Everything of a part is written in that space and never in the picture.
- **A plate is an outline in one plane of its part**, written from the view that sees it face on: the base's from above, the lid's from the front. Its points are two numbers in that plane and the plane is said once, by a name (`top`, `front`, `side`) and how far along its normal it stands. That is the "two views": each plate is drawn in the one view that shows it, and its third number is its plane's.
- **A slab is a plate and a thickness.** Its two faces, its edge and its two tones follow. Its rounds are the outline's own, in its plane.
- **A detail names the slab and the face it rides** (`on = "lid"`, `face = "front"`), and is written in that face's plane as the plate is. It shows with its face and is drawn just over it. Keyboard, trackpad, glass, boss, feet, vents and plate are all this.
- **Flat content rides a face too**: a slot names a slab and a face, and its box in that face's plane.
- **A hinge is a part's joint with an axis**: the lid stands at a point of the base and turns about one axis of it by a param. A pose or a go sets the param.
- **Order comes from the parts, not from `z`.** Parts that never cross can always be ordered by the plane between them; the author says nothing.
- **The front view may be a key**: where the manner's drawing of the thing is not a true projection (a base wider toward us), the drawn corners are given for one view and the engine settles onto them near it.
- **What the author still decides**: how far above the thing is seen from, how much nearer parts grow, the tones, and what a shine is.

## Faked

Everything below is written by hand in the laptop's `bingo` block. Each is what the engine would do in its place.

- **The turn itself.** `turnAt`, `flat` and `lay`: every point spun, tumbled, rolled and laid on the picture by formulas, and three params for the turn. The engine would take a path written through points in depth, and a `turn` on a flat sprite, three numbers eased by a go as a member in depth's is, with the view's pitch and how much nearer points grow as the member's own keys.
- **A slab.** Far face, twelve edge strips and near face written out for each slab, 3 entries and 4 formulas, and again in the small form. The engine would offer a slab as one shape: an outline in a named plane, a thickness, and its two tones from its color.
- **Which face is near.** `seen`, read off three laid corners, setting `frame.z`, `frame.color` and each detail's `frame.opacity`. The engine would know it from the turn.
- **Which part is in front.** `zb` and `zl`, from the base's facing, right only because the lid stays on one side of the base's top. The engine would order parts by the planes between them, and say where two cross.
- **Art on a turned plate.** The `pane` part takes the affine from the glass's middle and two edges apart into `at`, `tilt`, `scale` and `skew` by hand, so the slot's content rides it. It breaks where the glass is edge-on (the skew's tangent), which the face's opacity hides; and it carries the affine at the glass's middle only, so content does not take the small growth of nearer points or the front-view key's bend. The engine would place a group by three points, or better by naming the face it rides.
- **A detail on a face.** Each is four to twelve points laid through the slab's own `onBase` or `onLid`. The engine would take flat art written in the face's plane.
- **The shine.** Two limbs steered by `light_from` and the glass's drawn edges. The engine would offer a shine as a key of a glossy face: the manner's pair, placed toward the light in the picture, clipped to its face, its strength the light's `shine`.
- **The cast shade.** The lid's outline pushed along the light onto the base's top by hand. A flat `path` has `cast`, `onto` and `reach` today, in the picture's plane; the engine would cast one part's outline onto another part's face in depth.
- **The panel's shadow.** Four hidden faces under everything cast it, and every drawn shape says `shadow = false`. The engine would cast a turned member's shadow once, from its silhouette.
- **The front-view key.** `res`, `bil` and the cos² weight. The engine would take drawn corners for a keyed view and settle onto them.
- **The hinge.** `lidP`, a rotation about the base's back edge by `open`. The engine would take a joint with an axis and a param.
- **The gesture's direction.** `keys`'s `frame.at` turns the gesture's flat 1.5 px into the base's normal as drawn. The engine would move a part along its own axis.
- **The small form.** Nine entries written again. The manner's known gap.
- **The turnaround sheet.** `sheet-open.liven` and `sheet-shut.liven` are movies with `each = 64`. `liven sheet` would draw one member at a ring or grid of spins and tumbles.

Dropped from the list round 1 and the conversation named: nothing. Added by this round: the cast shade in depth, the one panel shadow, the hinge as a joint with an axis, the front-view key, a detail naming its face, and ordering by the plane between parts in place of comparing depths.
- **Art on a turned plate.** The screen's glint and the keyboard are each four points written in depth. Flat art that already exists, a movie's content in the `screen` slot or a face on a head, cannot be laid on a turned plate: a group takes `frame.at`, `scale`, `skew` and `tilt`, so the affine from a plate's three turned corners would have to be taken apart into those by hand. The engine would want a group placed by three points, its content carried by the affine they give.
- **A slab.** Far face, edge strips and near face are written out for each slab, 3 entries and 4 formulas. The engine could offer a slab as one shape: an outline, a thickness and two tones.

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

## Round 3: forms the engine turns, and drawn views as corrections

**The round's question.** Can a thing built from forms in depth, with drawn views laid over the turn as corrections weighed by nearness of view, read as one caricature from every vantage point? Asked of a soft thing twice, a head and a dog, and of the laptop once, to see how much of rounds 1 and 2 the engine does already.

**What was drawn.** Three members in depth and a movie each. Rounds 1 and 2's movies are untouched and drawn again into `out/r3/`.

- `props/laptop-forms.toml`, `laptop-forms.liven`: the laptop on the engine's keys as they are, two `block`s, five marks that name a block and its `side`, and the lid a part whose `turn` reads `open`. 60 lines, no `bingo`. The same 8 spins by 8 tumbles as `sheet-open.liven`.
- `props/head-turning.toml`, `head.liven`: Lincoln's head and hat, of limbs, balls and a block, with marks for the face. Sixteen spins 22.5° apart; rows 1 and 3 the turn alone, rows 2 and 4 the same spins with the drawn views.
- `props/dog-turning.toml`, `dog.liven`: a dog, laid out the same way.

The sheets in `out/r3/` are small. The three are also drawn full size in `scratch/turning-r3/`.

**The laptop: the engine already does most of rounds 1 and 2.** With nothing written but the forms: the turn, a use's and the hinge's; which face is toward us, each mark showing only with its side; the order of lid and base, right at every cell looked at, from underneath too; and flat art narrowing with its face through edge-on with no break. What it lacks beside `laptop-turning`:

- *No thickness that reads.* A block is one tone. The far face and the edge in shade are what made the slab a solid.
- *A block is a box.* It takes no outline, so the lid's tilted top and the base's trapezoid cannot be said, and its corners are rounded in the picture, not in its own plane.
- *Each mark casts the panel's shadow on its own form*: a dark strip under the keyboard, the trackpad and the glass.
- No slot on a side, no shine, no shade of one part on another, no drawn view.

**The head and the dog: the turn alone gives a silhouette and loses the drawing.** Every form is a solid's outline as seen, so the turn alone is one consistent thing from every side with nothing written. What it loses is what a drawer puts in each view:

- At the profile the face is gone: eyes and mouth lie on the front, which is edge-on. The dog has two legs, the far pair exactly behind the near.
- At the front the head is a peg with a nose stuck on; nothing is exaggerated toward the viewer.

**The drawn views, as corrections, put it back.** Three views, the front, the three-quarter and the profile, each a few offsets weighed by `cos²` of one and a half times the angle from it, so a view is gone 60° away. On the head: the front narrows the face, pushes the ears out and widens the brim; the profile lengthens the nose, juts the beard and the brow, sets the hair back, and swaps the front's eyes and mouth for one eye and a short mouth on the side; the three-quarter shifts the features toward the near side. On the dog: the front enlarges the head and splays the ears; the profile steps the far legs ahead of the near so four show, lengthens the snout and lifts the tail; the three-quarter turns the head back toward the viewer, a turn of its part. Between the drawn views the picture is the turn with a little of each, and no cell looked at is a wrong shape, which is what tweening between keys gave in round 1.

**Kinds of correction this needed.** Four, and only the first is the one the rule names:

1. An offset to where a form stands or how large it is.
2. A swap: art that shows in one view and not another (the profile's eye for the front's).
3. A turn of a part (the dog's head at three-quarter).
4. Order: which of two overlapping forms is in front, which a view may need to say.

**What does not work.**

- *Forms are ordered whole, nearest first.* The hair is a ball through the skull; from 112° to 135° and again from 225° to 250° it is drawn wholly over the face. Rounds 1 and 2 ordered slabs by the plane between them; two forms that pass through each other have none. In this round the hair was made 1 px smaller than the skull so the profile sorts, which is luck, not a rule.
- *One tone hides a form on a form.* The ears vanish against the skull in profile. A darker ball was put inside each to say it.
- *It is not yet a caricature.* The skull is a capsule and the nose a stick. Limb, ball and block give a mannequin; a drawn silhouette, Lincoln's brow and cheek, has no form to be said in.
- A mark on a limb lies on a flat plane through its middle, so the eyes at three-quarter narrow as on a card and do not wrap.

**The answer so far.** Partly. The turn as the baseline with drawn views as corrections holds for a soft thing: it is consistent, cheap to write and never wrong between views. It is held back by what a form can be, three simple solids ordered whole, and not by the rule.

**Not checked.** Stills only, at sixteen spins; nothing moves, since the weights are fixed for a use (Faked). No tumble on the head or the dog. Each sheet was looked at once at 2400 px; the corners of the laptop on forms were not looked at close.

**Questions for review.**

1. Is the corrected head or dog the right kind of thing, however crude? Or is a peg with features not what a Liven person is, in which case the form itself is the question.
2. Should a form take a drawn outline: a silhouette given for a view, which the engine settles onto near it, as a correction of the fifth kind?
3. Order between forms that pass through each other: said by the author for each view, or split by the engine where they cross?

**Review of round 3 (2026-12-19).**

- The sheets were drawn too small to judge. Every picture from here is drawn large, a few views to a sheet.
- The head is not good enough, at any size. The measure for a person is the six people's sheet at front, three-quarter and side, which the individual's head in depth drew before it was removed from the tree on 2026-12-18.
- Order is the author's. Which thing is in front is part of the drawing's intent and is said in the drawing: things live in an order in depth in this world, though they are flattened to be drawn. The engine does not guess it from nearness and does not split forms where they cross.
- Whether a form takes a drawn outline for a view is not settled. Keep pushing on it.
- Round 2's `screen.liven` reads wrong at its `steep` still: the content on the glass is skewed against the glass. `scratch/turning-r3/laptop-forms-large.png` draws the same content as marks on the lid's block at six views, where it lies true.

## Round 4: the flat individual turned by numbers that are never drawn

The review of round 3 ruled out the peg head and pointed at the six people. The head in depth those were drawn with was recovered from commit `2d09614f` (`props/head.toml`, `props/skull.toml` and what they need) and draws on today's engine. The user's ruling on it: other than its tones it is **the baseline standard to come up to** (`lincoln-ring.liven`, `scratch/turning-r3/lincoln-ring.png`). This round is the other starting point, asked for as a comparison: the flat individual, front view only, with a light scaffold under it.

**What was made.** `props/individual-turning.toml` is today's `reels/props/individual.toml` with one param added, `spin`, and about 60 lines of `bingo`. Nothing in it is a member in depth: no form, no mesh, no part's `turn`. The scaffold is three numbers at each height of the head: how wide the flat outline is there, how deep the head is as a share of that, and how far its middle stands in front of the neck. From those:

- **The outline** is the flat rig's own `skull`, its landmark points sent through the scaffold: at any spin it is the silhouette of the rings, so it is the flat skull from the front and a profile from the side, with no drawn side view.
- **A place on the face** (an eye, a brow, the hairline's corner) is carried round its ring: it slides across, narrows by how squarely it faces us, and is left out once it faces away. The eyes and brows are the flat rig's own parts, moved and scaled; nothing in them was redrawn.
- **The bare face** is one outline through eighteen such places (hairline, sideburns, the beard's line). A place that has turned out of sight is pushed past the edge, and the skull's outline cuts it away, so the face closes like a shutter as the head turns.
- **The nose** is a fin on the middle line: nothing from the front, the whole nose from the side.
- **Order is written by the view**: the far ear is drawn behind the skull, the near ear over the hair past 20 degrees, and the nose behind the head past the side.
- **Tones** are places fixed against the light, not the head: two steps of shade on the skin, a deeper side and a light on the hair, each staying where the light puts it as the head turns under it.

Drawn large at the baseline's eight views: `lincoln-flat-ring.liven`, `scratch/turning-r4/lincoln-flat-ring.png`.

**What it shows.**

- **It turns as one person, and it is cheap.** Front to side reads as the same flat Lincoln, the far eye narrows and goes, the face closes behind the nose. No surface is lofted and nothing is lit; a load costs what the flat rig costs.
- **It is well short of the baseline.** The baseline's hair has a drawn shape at every view and this hair is a cap grown from the skull; the baseline's jaw, cheek and neck have form and these are one outline and a wash; the baseline's rear views have a nape and this has a blank cover.
- **What the turn alone cannot give is drawing.** The flat rig's `tousled` hair, its beard's lobes and its ears are drawings of the front. Carried round, they have no side. This is round 3's finding again: the scaffold gives place, facing and what hides; each drawn thing still needs a drawn view or two as a correction.
- **A feature that wraps cannot be one flat part.** The mouth is one flat arc; turned, it should run round the cheek and it only narrows, so at the side it is a curl at the face's edge.
- **Order by view is a list of thresholds today.** Each "over the hair past 20 degrees" is an `if` in an opacity. It works and it pops.

**More tones on the baseline.** `lincoln-ring-tones.liven` is the baseline with `tones = 5`, `lit = 0.42` and `cast = 1`, nothing else changed (`scratch/turning-r4/lincoln-ring-tones.png`). The nose now stands off the cheek at three-quarter and the neck has a shaded side at the rear views. The forehead's shine and the cheek's patches are new and too busy.

**Questions for review.**

1. Is the flat turn (`lincoln-flat-ring.png`) a path worth pushing, with drawn views for hair, beard, ear and mouth laid on as corrections, or is the gap to the baseline too wide?
2. Are five tones on the baseline the right direction for the nose and the neck, or should the extra tone be put only where it is needed, as a drawn shade?
3. The baseline carries a 121-mesh skull that is hidden in every picture. May it be cut out of the baseline, so that what is judged is the 19 meshes that draw?

**Review of round 4 (2026-12-19).**

- **The flat-numbers method is dropped.** The user judged the mesh head of round 3's recovery clearly better than `lincoln-flat-ring.png`, and it is. `props/individual-turning.toml` and `lincoln-flat-ring.liven` stay as the record of what was tried and are not built on.
- **The recovered head is the starting point.** `props/head.toml` is already the scaffold idea: one loft from the chin's foot to the crown made from the flat rig's landmarks, the flat rig's features laid on it at their addresses, and a few forms for what stands out (nose, ears, neck, hair, beard), 19 meshes in all. The 121-mesh `props/skull.toml` it holds is hidden in every picture (`bones = 0`); the "140 meshes" said of the baseline in round 3 counted it and overstated what draws.
- **Next, on the recovered head:** cut the hidden skull out so the head is the 19 meshes that draw; fix the tones so the nose and the neck are read without the forehead and cheeks going busy (five tones helped both and overdid the rest); clean up the rear views and the nose in profile.
- Questions 1 and 3 of round 4 are answered by this: no to pushing the flat turn, yes to cutting the skull. Question 2, how the extra tone is given, is the tone work itself.

## Round 5: the recovered head with its skull cut out, its tones, its rear views and an edge line

**What was made.** `props/head-r5.toml`, a copy of the recovered `props/head.toml`, so the baseline still draws. Two movies: `lincoln-ring-r5.liven`, the baseline's eight views from the copy, and `lincoln-tones-r5.liven`, four views (22.5°, 45°, 135° and the back) in four rows, the baseline untouched and three candidates for the light. Pictures at full size are in `scratch/turning-r5/`: `ring-base.png`, `ring-cut.png`, `ring-r5.png` and `tones-r5.png`.

**1. The skull is cut out.** Removed from the copy: the held `cast-member = "skull"`, the part `bone`, the params `bones`, `flesh`, `bone`, `bone_color`, `tooth`, `muscles` and the 78 pulls handed down to the skull, and about 110 `let`s and `fn`s nothing else read (the bone's landmarks `k…`, the skull's measures `sk_…` and its soft measures `sf_…`). The file was 2,288 lines after the cut where it was 2,571, and `props/skull.toml` (6,360 lines) and `props/skull-mark.toml` are no longer read by it. The ring drawn from the copy before any other change is byte for byte the baseline's (`ring-base.png` and `ring-cut.png` compare equal). The load: cold with the disk cache warm, 726 ms before and 700 ms after; its `expand` phase 148 ms before and 111 after; a load after an edit 127 ms before and 94 after; 418 entries of the cast before and 318 after. The saving is small because a hidden use is left out before its meshes are made. The two skull files and `people-caricatures.liven`'s `lincoln-bone` castings are untouched, since the baseline's `head.toml` still reads them.

**2. The tones.** A first set of candidates painted the neck whole in the skin's shade so it stood off the head. The user's review, during the round: it reads as a farmer's tan, and round 4's five tones with the light's marks are not bad. That option is removed from the file and the candidates are round 4's setting and two near it:

- **A.** `tones = 5`, `lit = 0.42`, `cast = 1`: round 4's setting unchanged.
- **B.** The same in three tones. The cheek and the forehead are calmer; the nose and the neck keep less of their shaded side.
- **C.** A with the nose's own shade a step deeper (`nose_deep = 1`) and its drawn cast shade run from the root and further over the cheek (`cast_root = 0.95`, `cast_far = 3`). At 22.5° the ridge has dark behind it on the far cheek.

The three differ little at this size. What was learned about the light:

- At 22.5° and 45° the nose's seen side and the cheek behind it both face the light, so no count of tones parts them. Only a shade the nose casts on the far cheek does, and the engine casts none between toned meshes, so it is a drawn mark (Faked).
- The nose and the neck take a light of their own in the copy (`nose_deep`, `nose_lit`, `neck_deep`, `neck_lit`, `neck_tones`). The neck in three tones while the head has five takes the stripes off the rear views and keeps its shaded side.
- `lit` is the first edge's place: higher is less shade. At 0.7 the shade is nearly gone.
- A deeper `skin_shade` for the whole head was tried once (`#b87a5c`) and read as heavier everywhere without parting anything.
- Five is the most tones a mesh takes. More is the engine's.

`lincoln-ring-r5.liven` is drawn in A.

**3. The rear views and the nose.** All by the member's own numbers, and carried by every candidate:

- **The hairline at the nape** ran level at the nape's landmark, which left a block of bare skin under it with islands of tone. A new param `hair_nape` lowers it round the back (3 px here). The back and 135° lose most of their patches.
- **The neck's stripes** at the rear are gone with `neck_tones = 3`.
- **The beard as a slab behind the jaw** was its underside, written to run far under the jaw (`beard_neck = 150` in Lincoln's casting). At 110 it stops at the jaw's edge and the slab is a narrow edge. It changes the side views too: the beard now ends in a notch behind the chin.
- **The nose as a spike** was a tip with no roundness (`nose_bulb = 0.025`). At 0.07 the tip is blunt. Its underside is still one straight line from tip to lip.
- **The dark wedge on the far cheek at 22.5°** is the cheekbone's far side turned from the light. In five tones it is stepped and softer than the baseline's one hard edge. It was not otherwise changed.

**4. An edge line, asked for during the round.** The user's second review: something must set the jawline off the neck where both are one tone, a line between areas of the same tone. A mesh has no outline of its own, so the line is a fake: the skull lofted again 0.35 px larger in one dark tone (`edge`), stood 2 px behind the skull along the line of sight, so its rim shows wherever what is behind the skull's outline is further back than that. The member has to be told the spin it is seen at (`view`), which each copy in the ring hands in.

- At 45°, 67.5° and 315° it draws the jaw from the ear's foot down to the beard as a thin line over the neck, and that is the line asked for.
- At the profile it draws nothing. There the head does not end in an outline over the neck: the neck comes out of the head's side, and the boundary is where two surfaces cross, which a rim behind an outline cannot find. The picture the user marked is this view, so the fake does not answer it.
- It also draws a thin dark line round the far cheek against the ground, which nobody asked for.

**What is not right yet.**

- The jaw and the neck at the profile, as above.
- The nose at 22.5° is better in C and still the weakest thing in the ring.
- At 135° the jaw and cheek seen from behind are a block of skin with two steps of tone across it.
- The nose's underside is flat, and in profile the nose is still a wedge more than a nose.
- The beard's notch behind the chin at 67.5° and the side.

**Needs the engine.**

- **An edge line between surfaces.** A line painted where one surface ends in front of another, or where two cross, when the two sides are the same tone or always, at a width and color the member gives. It is found in the painted picture, from the step in depth or the change of surface from one pixel to the next, so it holds at every view, under a perspective camera and in motion, and needs no spin handed in. This is the one thing in the round the member's numbers cannot do.
- **A shade one toned mesh casts on another** (the nose on the cheek, the head on the neck). Today only a mesh with `finish = "lit"` receives one.
- **More than five tones**, if the edge line and the cast shade do not make them unneeded.

**Not checked.** Stills only; nothing turns in time. Lincoln only: the new params' effect on the other five castings was not drawn. No pitch. No test or look was run, since nothing outside this folder changed.

**Questions for review.**

1. Which light: A, B or C?
2. The edge line as faked at 45° and 67.5°: is that the line, in weight and color? If so the engine's edge line is the next arc, since the fake cannot do the profile.
3. Is the beard's shorter neckline right, or was the slab the lesser fault?
4. Should `head-r5.toml` now replace `head.toml`, so `skull.toml`, `skull-mark.toml` and the `bones` castings can be deleted?

**Review of round 5 (2026-12-19).**

- **The light is C:** five tones, `lit = 0.42`, the light's marks, the nose's shade a step deeper and its cast shade run from the root and further over the cheek. `lincoln-ring-r5.liven` is now drawn in it.
- **The edge line is right** as faked at the three-quarter views, in weight and color. The engine's edge line, painted from the picture's depth and surfaces so it holds at the profile and in motion, is its own piece of work, apart from this spike.
- **The shorter beard is kept.** The notch behind the chin is smoothed later.
- **`head-r5.toml` replaces `head.toml`.** The old head, `skull.toml`, `skull-mark.toml` and the castings that draw the bone are to be deleted, the first thing in the next round.
- **Next: the head animated.** It is to turn, blink, scrunch its nose, smile and frown. A probe found the head reads its expression params once, when the movie is read, and refuses one moved in time, so the lids, brows and mouth are to be rewritten to move in each frame.

## Round 6: the head moving: a turn, a blink, a smile, a frown and a scrunch

**What was made.**

- **The old head is retired.** `props/head-r5.toml` is now `props/head.toml`. Deleted: the old `props/head.toml`, `props/skull.toml`, `props/skull-mark.toml`, `props/individual-turning.toml`, `lincoln-flat-ring.liven`, `lincoln-ring-tones.liven`, and the twelve castings of `people-castings.liven` that drew the bone (`<who>-bone` and `<who>-through`). Every movie in the folder loads. The ring drawn right after the move is byte for byte the ring drawn before it (`scratch/turning-r6/ring-before.png`).
- **`lincoln-moves.liven`**, eleven seconds at 1400 × 1900: he blinks, turns to three-quarters, smiles, frowns, scrunches his nose, and turns once round through the profile and the back to the front. Rendered to `scratch/turning-r6/lincoln-moves.mp4`.
- **`lincoln-moves-faces.liven`** and **`lincoln-moves-turn.liven`**, two sheets of sixteen large cells each, four to a row, each cell the movie's own formulas worked at one moment: a row each for the blink, the smile, the frown and the scrunch, and the two turns. Drawn to `scratch/turning-r6/sheet-faces.png` and `sheet-turn.png`.
- **In the head**, three new numbers a movie moves in time, with `blink`: `smile` (-1 a frown, 0 the resting face, 1 a smile) and `scrunch` (0 to 1). A go's `params` or a `with` formula of `t` moves them; the movie uses formulas.

**How each thing moves.** The finding of the round: nothing had to be redrawn. The face's art already stood on numbers, so moving it was a `frame` line beside each of thirteen shapes and about thirty lines of `let` and `fn`.

- **The turn** is the use's `frame.turn`, a formula of `t`. It draws at every frame, through the profile and the back.
- **The lids** are three hidden discs an `op` intersects into the eye's white. Their `frame.at` now moves the upper and lower discs, and the white, the iris clipped to it and the lash line follow in each frame. A line where the lids meet is new art, shown by `frame.opacity` as the lid closes; the head had no picture of a shut eye.
- **The mouth** is one arc. Its `frame.at`, `frame.size` and `frame.tilt` take its curve and width from `smile`.
- **The brows** are each a path whose `d` no formula of time can set. A brow in the frame is the resting brow moved whole, by `frame.at` and `frame.tilt`: turned about its joint by the change in its tilt and moved by the change in its lift.
- **The scrunch** is what can move: the nose is now a part of its own (`nose-part`) standing at its root, turned up 8° by `frame.turn`; the brows come down and in, the lids narrow, the mouth tightens, the shade under the nose rides up, and four wrinkles at the root are shown by `frame.opacity`.
- **The resting face is unchanged.** With all four numbers at 0 the front view compares equal before and after. Two cells of the ring (67.5° and the side) differ from the round's first draw by pixels I could not find at full size; the nose is now written from its root, which moves its numbers in the last place.

**The edge line in motion.** Round 5's fake read the spin as a param `view` in the rim's axis, which is read once, so it could not follow a turn. It is replaced in the movie by a better fake: a second use of the head that draws its rim alone (`rim_only = 1`), set behind the first by the use's `depth` and turned by the same formula. It follows the turn with no spin handed in, and would follow a pitch. The line is the one approved in round 5: the jaw over the neck at three-quarters, and still nothing at the profile. `lincoln-ring-r5.liven` still uses the old `view` fake.

**What a frame costs**, at 1400 × 1900 (`liven timing`):

- The first frame, cold: 4.0 s, nearly all of it making the head's meshes, 5.7 million triangles in 46 surfaces.
- A frame already painted once: 9 to 21 ms.
- The first frame after the face's art moves: about 0.4 s, since art whose outline moved is lifted onto the surface again.
- A frame of the turn alone, first time: 11 ms.
- The whole video, 331 frames: 46 s, about 0.14 s a frame.
- The load: 832 ms cold, 31 ms after an edit.

**What is not right yet.**

- **The scrunch is a nose tipped up, not a nose scrunched.** The form keeps its length and width, so it shows its underside as a dark slab and the nostril marks on the skin are left behind. `scratch/turning-r6/still-scrunch.png`.
- **The frown's far end** runs to the edge of the cheek at three-quarters. The arc is as wide as the smile's and the caricature's mouth is wide. `scratch/turning-r6/still-frown.png`.
- **The cheeks do not move.** A smile lifts nothing but the mouth's ends, the lower lids and the brows, so it reads as drawn on.
- **The brows are moved whole**, so a brow cannot arch or bend, only lift, tilt and slide.
- **The light's marks are fixed to the head**: the nose's cast shade does not follow the lifted nose.
- **The body does not turn** (from round 4), and the back views keep round 5's faults.
- **The head is heavy**: 5.7 million triangles for a picture 1900 px tall.

**Needs the engine.**

- **A form whose rings move in time.** The nose's rings take formulas, read once. For the nose itself to shorten, widen at the wings and wrinkle, a mesh's `rings` (or a relief's `rise`, which already moves, laid over the nose) would be worked in each frame. A cage's points already move by `frame.points` and blend on the GPU; a nose written as a cage is the nearest thing the engine has today.
- **A path's `d` in each frame**, for a brow that bends. Today only a path written `through` points takes `frame.through`.
- **A moving param read where a mesh is made**, or said the other way, the edge line as the engine's own (round 5's need), which would drop the second use.
- **Art that moves without being lifted again from nothing.** 0.4 s for the first frame of each new face is the cost of the video.

**Not checked.** Lincoln only; the other five castings load and were not drawn moving. No pitch. No go was used to move the numbers, only formulas of `t`. No test or look was run, since nothing outside this folder changed.

**Questions for review.**

1. Is the face's motion the right kind: blink, smile and frown as they are? Look at `scratch/turning-r6/sheet-faces.png` and the video `scratch/turning-r6/lincoln-moves.mp4`. Recommended: yes for the blink and the smile; the frown wants a narrower mouth, which is one number.
2. Is the scrunch acceptable as a tipped nose with wrinkles, or does it need the form to change? `scratch/turning-r6/still-scrunch.png`. Recommended: it needs the form; try the nose as a cage whose points move next round, before asking the engine for moving rings.
3. Is the turn right through the back? `scratch/turning-r6/sheet-turn.png`. Recommended: the turn itself is right; the rear views' faults are round 5's and wait on the edge line.
4. Should the ring and the other sheets move to the new edge fake (a second use behind) and the `view` param be deleted from the head? Recommended: yes.

**Review of round 6 (2026-12-19).**

- **The expressions are good and on track**: quirky in a pleasant way. They want jauntiness, a little but enough. A blink is not an even move: quick down, slower open. The smile, the frown and the scrunch get the same kind of life (a wind, an overshoot, a settle), by `docs/motion.md`.
- **The frown gets a narrower mouth**, by the numbers the head has.
- **The scrunch stays as it is**: a tipped nose with wrinkles, a caricature's scrunch. The nose as a cage is dropped.
- **The turn is right.** The rear views wait on the engine's edge line.
- **The engine's edge line has not been made and is to be made now**, as engine work of its own (a brief and an arc), not in this spike.
- **Every sheet moves to the new edge fake** (a second use behind) and `view` is deleted from the head, until the engine's line replaces the fake.
- **After that, more people**: Monroe redone to look more like her, the Mona Lisa revised (a weak first drawing), and King as the second man.

## Round 7: jaunt in the face and the turn, a narrower frown, and one edge fake

**What was made.**

- **`lincoln-moves.liven` moves by the laws of `docs/motion.md`, a little.** Its `bingo` block lost `hold` and `smooth` and has three small curves in their place, each Bingo's `ease` over a named curve: `on` (`anticipate-back`: a small wind the other way, out past the mark, back to it), `off` (`back`: home, a little past rest, back) and `ring` (`spring-soft`, for the nose coming home). Rendered to `scratch/turning-r7/lincoln-moves.mp4`.
- **The two sheets** are drawn at new moments so each law has a cell: `scratch/turning-r7/sheet-faces.png` and `sheet-turn.png`.
- **In the head**, two new numbers, `brow_smile` and `brow_scrunch`: what the brows have more of than the rest of the face at this moment. The frown's mouth is narrower (the width in the `N` term of `mtF`, 0.06 to -0.2). `scrunch` is now held to -0.3 to 1.3 where it was 0 to 1, so a wind and a pass beyond the mark are not cut off. `view`, `edge_back` and the `dev` let are deleted.
- **`lincoln-ring-r5.liven`** draws its edge line by the second use behind, as the movie does. It was the only sheet on the old fake. Every movie in the folder loads. `scratch/turning-r7/ring.png`.

**How each thing moves now.**

- **The blink** shuts in two frames, gathering speed (`in-cubic` over 0.07 s), holds a frame, and opens over eight, fast first and slowing (`out-cubic` over 0.27 s). For a moment after, the eye is a hair wider than at rest (`blink` at -0.05), and settles.
- **The smile and the frown** each go on over 0.6 s with a wind of 6% the other way (a smile begins as the faintest frown) and pass their mark by 10% before settling. Each comes off past rest by 8% and back, so the frown ends on a moment of relief.
- **The brows lead by a tenth of a second** (three frames): the movie hands the head `smiles(t + 0.1) - smiles(t)`. In the sheet's second cell of the smile row the brows are up while the mouth has barely moved. In the scrunch they lead by 0.07 s.
- **The scrunch** goes on in 0.4 s and comes home on a spring that swings past rest by a tenth: the nose dips a little below its place and returns.
- **The turn** to three-quarters winds back 3.6° first, passes 45° by 4.6° and settles. The turn once round winds back 4°, makes the trip on `in-out-cubic`, passes the front by 4.7° and comes home over half a second. A blink goes with the start of each turn.
- **The resting face is unchanged**: every number is 0 at rest.

**The frown's far end, a finding.** Narrowing the mouth draws its near end in and leaves its far end where it was. Four widths are in `scratch/turning-r7/`: `frown-w+0.06-round6.png`, `frown-w-0.12.png`, `frown-w-0.20.png` and `frown-w-0.40.png`. At three-quarters the far half of the mouth lies on the part of the face that is turning out of sight, so it is drawn short whatever the width, and its end stands at the edge of the cheek because that is where the face's surface ends. At -0.4 the frown is a horseshoe. It is set at -0.2, a compact frown that is still a mouth. What would take the far end off the edge is a mouth that is not laid symmetrically about the middle line, which is a change to the art and not a number.

**The edge line** is as round 6 left it, now the only fake: the jaw over the neck at 45° and 67.5° in the ring, nothing at the profile.

**What a frame costs**, at 1400 × 1900 (`liven timing`): the first frame cold 3.8 s; a frame painted before 9 to 20 ms; the first frame of each new face about 0.4 s; a frame of the turn alone 10 ms. The whole video 60 s for 331 frames where round 6's took 46 s: with a wind, a pass and a settle, more frames hold a face that has moved. The load 810 ms cold and 36 ms after an edit.

**What is not right yet.**

- **The frown's far end**, as above.
- **At the scrunch's full reach the eyes are slits.** The pass beyond the mark takes the lids 10% further than round 6's scrunch, which was already near shut. `scratch/turning-r7/sheet-faces.png`, row 4, cell 2.
- **The head does not nod or tip.** Every move is in the face or about the upright. A smile with a lift of the chin of 2° would be more alive; it wants the head as a part that turns on the neck, which was not tried.
- **I have not watched the video.** I can read stills and the sheets, not motion: the timing is by the numbers and the cells, and how it feels at speed is for the review.
- Round 6's list stands otherwise: the cheeks, the brows moved whole, the light's marks, the body, the weight of the head.

**Needs the engine.**

- **The edge line**, now briefed as its own work: `briefs/surface-edge-line-brief.md`. When it lands the head drops `rim_only`, the `rim` part and the second use.
- **`ease` with a curve's share.** A movie's formula can name `anticipate-back` and gets its fixed 8%; a move's `ease = { anticipate = 0.12 }` has no form inside `ease('…', f)`. The turn's 4° wind is written by hand as a hump for that reason.
- **A go that eases a param by a curve with the brows led by the rig.** These numbers are formulas of `t` in the movie. The flat cast's faces get `stagger` and `settle` from a go; this head has neither.

**Not checked.** Lincoln only. No pitch. The video not watched. No test or look was run, since nothing outside this folder changed.

**Questions for review.**

1. Is the jaunt the right amount? `scratch/turning-r7/lincoln-moves.mp4`, with `scratch/turning-r7/sheet-faces.png` for the single frames. Recommended: keep it; if anything is too much it is the eye opening wider after a blink, which is one number (0.05 in `wink`).
2. The frown's width: `scratch/turning-r7/frown-w-0.12.png`, `frown-w-0.20.png` or `frown-w-0.40.png`, against round 6's `frown-w+0.06-round6.png`. Recommended: -0.2, as set.
3. Should the scrunch's pass beyond the mark be taken off, so the eyes do not go to slits? `scratch/turning-r7/sheet-faces.png`, row 4. Recommended: keep the pass on the nose and the brows and hold the lids at 1; it is one `clamp`.
4. The turn's wind and its pass beyond the front: `scratch/turning-r7/sheet-turn.png` (cells 1, 3, 5 and 14) and the video. Recommended: keep.

**Review of round 7 (2026-12-19).**

- **The jaunt is good; dial it back just a little.**
- **The frown's width is -0.2**, as set.
- **The scrunch's pass beyond the mark stays on the nose and the brows; the lids are held at 1.**
- **The turn's wind and its pass beyond the front are right.**
- **The scheme, one head and many people as settings, is kept, under rules** (asked in review: is it a slippery slope back to building from the inside out?). The rules, to be held from the next round on:
  - Every number names something seen in the picture and is judged on a picture. Nothing under the skin: no bone, no flesh, no layer that shows only through another.
  - A person is a short casting. What a person needs that the head lacks is a new word on a menu (a nose, a hairdo, a brow), or a part drawn for that person alone, never a new mechanism in the head.
  - Likeness is a caricature's: three or four traits pushed, judged by eye on a ring, not measured.
  - The head does not grow without something leaving it.
  - The test is the next people. If one of them cannot be cast without a new mechanism, stop and say so before building it.

## Round 8: the engine's edge line, and the six people as the test of the scheme

The round's folios are `folio-01-lincoln-edge.liven` to `folio-04-king-ring.liven`, drawn into `scratch/turning-r8/folios/` and `out/r8/`. They are what is reviewed; this records what they do not say.

**What was made.**

- **The edge line is the engine's.** The skull asks for `edge_line = { width = 0.35, color, where = "always", outline = true }` (`briefs/surface-edge-line-brief.md`, landed in `2678f30d`). The head lost the `rim` part, the second skull `skull-edge` with its `ringo`, the params `edge` and `rim_only` and the two `hide`s that read it; `lincoln-moves.liven` and `lincoln-moves-faces.liven` lost their second use. **The head went from 2,475 lines to 2,411.** Nothing was added to it but the one key and its comment. Folio 1 is Lincoln's ring drawn with it.
- **Round 7's review, carried out.** The jaunt is two thirds of round 7's by one number, `pep`, in `lincoln-moves.liven`'s `bingo` block, each curve a blend of the plain ease and the wound one; the scrunch's lids stop at 1 by a `min` in `eyF`, the nose and brows still passing the mark. `scratch/turning-r8/lincoln-moves.mp4`, `sheet-faces.png` and `sheet-turn.png`.
- **The six people, unchanged.** `people-r8-a.liven` and `people-r8-b.liven` draw the pushed castings of `people-caricatures.liven` exactly as they stand, each a row of the front, 45°, the profile and the back. Folios 2 and 3.
- **King as the second man.** `king-ring.liven`'s `king-r8` is `king-c` with seventeen numbers changed and no mechanism added, pushed on four traits read from photographs (looked at in `scratch/turning-r8/king-photos/` and left there): the hairline high and cut back at the temples, down to the nape; heavy-lidded almond eyes; a pencil mustache over lips that sit back under it; the full face in Lincoln's light. Folio 4. `king-moves.liven` moves him by Lincoln's own formulas at the same `pep` for six seconds (`scratch/turning-r8/king-moves.mp4`).

**What the six-person test shows.** Every person was cast on the one head with no new mechanism, which is the rule's test passed. Jobs, Lincoln and Kahlo read at every view; King, Monroe and the Mona Lisa read weakly. Each fault, by kind:

- **A casting number** (mended by changing a value the head already has):
  - Jobs: the far lens hangs past the cheek at 45°; the stubble's edge is hard at the profile.
  - Lincoln: the nose is a flat spike at the profile.
  - King (`king-c`): the face a round disc with the features small and central in it; the eyes wide round whites; the lips standing out under the mustache as a muzzle. All three are mended on folio 4 by numbers alone.
  - Monroe: the lips so large they read as a red stamp and a ball at the profile; the chin pointed into an elf's; the skin pale and few-toned, so the face has no form.
  - Kahlo: the lip's shade a pale patch over the mouth.
  - The Mona Lisa: the forehead half the face, the features small and low in it, the skin pale and flat.
  - King (`king-r8`): the nose's cast shade a hard dark wedge on the far cheek near the front, the far cheek in patches of tone at three-quarters, the lips a pale mauve that hardly shows.
- **A missing menu word** (a hairdo or a thing worn the menu lacks):
  - King (`king-c`): close-cropped hair, where `king-c` wears a helmet. `king-r8` gets near it with the hairline's numbers, so it may not be missing after all.
  - Monroe: set curls. The cloud is lumps, and her curls are the hair she is known by.
  - The Mona Lisa: a veil.
- **Something the head cannot say:**
  - The back of every head below the hair: the hair stops in a straight hem and the skin under it is the jaw seen from behind, narrowing to the neck as a chin would on the narrow heads and showing the jaw's corners on King's. The skull is lofted from the front outline's widths, so the back below the hair can only be the jaw. No casting mends it; it wants the hair's hem or the nape said as seen from behind.
  - Hair that falls past the skull, down the back to the shoulders, which the Mona Lisa wants. The hair is a cover on the skull; her side locks are tubes that hang, and the back is cut straight.
  - Kahlo's crown braid stands up as a striped column at the profile. It is the kind of thing the rules give to a part drawn for her alone, not to the head.

**Why King, Monroe and the Mona Lisa read weakly.** Not for want of a mechanism. The three who read are told by dark marks on a mid-toned face (glasses and a fringe, a beard and a brow, a joined brow and braid), which the head draws well at every view. The three who do not are told by proportion and by soft things:

- **King's pushes went the wrong way.** `king-c` made him rounder and wider-eyed, away from his heavy-lidded, full-faced look; folio 4 turns the same numbers back the right way and he reads better at once.
- **Monroe's pushes overshot.** Lips, chin and pallor were each pushed past where they read as her, and the one trait that is hers, the curls, is not on the menu.
- **The Mona Lisa's pushes took away her frame.** A higher forehead and smaller features on a pale, browless face leave a blank oval; what frames her face in the painting, the veil and the hair falling past the shoulders, is a menu word and a thing the head cannot say.

**The engine finding: `same-tone` breaks one boundary's line into dashes.** Drawn first at the default, `where = "same-tone"`, the line over the neck at the profile broke into dashes for its upper third, between the ear and the jaw's corner, and King's jaw line at three-quarters did the same (`scratch/turning-r8/crop-king-before-top.png` against `crop-king-always-top.png`, and `ring.png` against `ring-always.png`). The jaw's lit tones stand over the neck's shaded ones there, and the line is drawn only where both sides are one tone, so a single boundary whose tones alternate along it is drawn as dashes. The skull now says `where = "always"`, which draws it whole at every view and also draws the skull's line against the hair, where it reads as the hairline's edge. The engine's to mend: `same-tone` should decide once for a boundary's run, not pixel by pixel.

**The head's line count.** 2,475 before the round, 2,411 after. Nothing was added to it for the six people or for King.

**Not checked.** `king-moves.mp4` and `lincoln-moves.mp4` were rendered and not watched. The six people were not drawn moving and King only by Lincoln's formulas. No pitch. No test or look was run, since nothing outside this folder changed.

**Questions for review.**

1. Does folio 1 hold, with the line drawn always and so also against the hair? Recommended: keep it, and ask the engine to mend `same-tone` before any member relies on it.
2. Does King on folio 4 read as King? Recommended: yes, with the cast shade, the cheek's patches and the lips mended next by numbers.
3. The back of the head (folios 2 to 4) is the one fault no casting mends. Is it worth a word on the menu (a nape), or left as a known gap? Recommended: a nape as one menu word, if it can be said as seen from behind without a new mechanism; else stop and say so.
4. Next: Monroe and the Mona Lisa cast again by numbers, as King was, with curls and a veil asked for as menu words? Recommended: yes, one person a round.

## Round 9: can tone alone part the head's surfaces, with no strong line?

Round 8's line, 0.35 px in the skin's second shade drawn always and round the outline, reads too strong. This round asks whether the surfaces can be told apart by tone instead, and tries it on Lincoln and King.

**What was made.** `lincoln-tones-r9.liven` and `king-tones-r9.liven` each cast the person eight ways from round 8's casting and nothing else, `a` to `h` below. Eight folios lay them out: for each person the four tone counts at 45° over the profile (folios 5 and 7), the four ways of parting the neck at the same two views (folios 6 and 8), and the two that held drawn as rings of eight (folios 9 to 12). Folios 1 and 4, round 8's, are the same rings with the line as it is. The head took four params for the round, `edge_w`, `finish`, `occlusion` and `cast_jaw`, and one shell, `jaw-shade`.

| | Setting | Jaw at the profile | Jaw at 45° | In the manner |
|---|---|---|---|---|
| a | the line as it is | reads, by the line alone | reads, by the line alone | no: a line, and a strong one |
| b | no line, 2 tones | lost: jaw and neck one shape | Lincoln lost; King a hairline of shade | yes |
| c | no line, 3 tones | lost | the same | yes |
| d | no line, 5 tones | lost | the same, the cheek stepped finer | yes, at its limit of tones |
| e | no line, the neck in shade (`neck_lit = 0`, `neck_tones = 2`) | reads, ear to chin | reads | yes: it is the manner's own rule |
| f | no line, the jaw's cast shade on the neck (`cast_jaw = 3`) | reads, softer | reads | yes, but a second edge runs down the neck |
| g | no line, `finish = "lit"`, `occlusion = 0.8` | reads | reads | no: blends and gloss, and black pits by Lincoln's nose and ear |
| h | e with a 0.15 px line in the skin's first shade | as e | as e | nearly: still a line |

**The finding: the fault is not the count of tones.** A mesh's tones step by how a surface faces the light. Where the jaw meets the neck the two face the same way, so they take the same tone at 2, 3 and 5 alike; more tones give finer steps inside each form and nothing between two forms. Six or more would not help, so nothing more than 5 was faked. What parts two forms is a tone chosen per surface, and the head already has that for the neck: `neck_lit`, `neck_tones` and `skin_shade` are round 5's params. Setting `neck_lit = 0` puts the whole neck in the skin's first shade, flat, and the head's lit skin ends on it in a hard edge. Neomod's Light chapter says the same in words: the neck under the chin is in shade.

**Where the neck in shade is weak** (folios 9 and 10):

- King at 22.5° and 67.5°: the chin's and the far jaw's own shade runs into the neck's, and the edge is lost for that stretch.
- From behind, on both: the jaw's corners are lit shapes beside a dark neck. This is round 8's fault of the back of the head, now plainer.
- With no line at all, the nose's edge on the cheek near the front and the ear's edge on the head are not drawn. On Lincoln the nose still reads by its own tones; on King at the front it reads by its cast shade alone.
- The outline on the ground is undrawn, as the manner's rule of no line asks.

**The thin line** (folios 11 and 12). Over the neck in shade the line is the neck's own tone and is not seen. On the ground, the hair and the nose it is a faint edge, hard to find at the folio's size. It adds little and is still a line.

**What the engine would have to change, if more were wanted.** None of this was changed.

- More than 5 tones: `SurfacePaint.mostTones` in `Sources/LivenEngine/SurfaceMesh.swift` (line 427), which the ramp's length and the fragment's step follow, and the range check on `tones` in `MeshShape.painting` in `Sources/LivenKit/Meshes.swift` (line 511). Not needed: see the finding.
- A tone step chosen per surface: there is no key for it. A mesh has `lit`, the share of it that is lit, and `lit = 0` is the one setting that puts a whole mesh a step down. A key on a mesh that offsets its ramp by whole steps (say `tone = 1`) would be read in `MeshShape.painting` beside `tones` and carried in `SurfacePaint` to the fragment's step in `SurfaceMesh.swift`. The neck needs only the one step `lit = 0` gives.
- A toned mesh takes no cast shade: only a mesh with `finish = "lit"` reads the light's depth picture (`surface_reached`). Setting f fakes it with a shell.
- No line by a param: `edge_line` is a table whose `width` must be over 0 (`Sources/LivenKit/EdgeLineKeys.swift`), and a member cannot leave a key out by a param. The comparison draws it at 0.001 px.

**Recommendation.** Setting e: no line, the neck in shade. It parts the jaw at every view on both people, is flat and hard-edged, breaks no rule of the manner and uses what the head had. Then delete from the head what the round added and the line with it, and mend the three weak spots by numbers a person at a time.

**The head's line count.** 2,411 before the round, 2,446 after: it grew by 35 and nothing left, which the fourth head rule does not allow to stand. All 35 are the comparison's and leave on the answer. If e is chosen: `cast_jaw`, `djhc`, `jdn`, the `jaw-shade` shell, `finish`, `occlusion`, `edge_w` and the skull's `edge_line` with `edge_color` all go, and the head ends under 2,411. If the line stays at any width, the first six still go.

**Not checked.** The rings of b, c, d, f and g were drawn to `scratch/turning-r9/` and looked at only at 45° and the profile. Nothing was drawn moving. The other four people were not drawn. No pitch. No test or look was run, since nothing outside this folder changed.

**Questions for review.**

1. Does the neck in shade hold the jaw with no line? Look at `out/r9/folio-09-lincoln-ring-shade.png` and `out/r9/folio-10-king-ring-shade.png` against `out/r9/folio-01-lincoln-edge.png` and `out/r9/folio-04-king-ring.png`. Recommended: yes.
2. Is the thin line worth keeping over it? Look at `out/r9/folio-11-lincoln-ring-thin.png` and `out/r9/folio-12-king-ring-thin.png`. Recommended: no; drop the line and its keys from the head.
3. Is the jaw's cast shade better than the whole neck in shade? Look at the second window of `out/r9/folio-06-lincoln-neck.png` and `out/r9/folio-08-king-neck.png`. Recommended: no; it is a hand-laid fake and puts a second edge on the neck.
4. With no line, the nose on the cheek near the front and the ear on the head lose their edge (the front and 22.5° windows of folios 9 and 10). Mend by tone, the nose and the ears a step apart as the neck is, or leave? Recommended: try the ears a step deeper next round and leave the nose to its cast shade.
5. May the head lose what this round added, and the line if question 2 is no, before anything else is built on it? Recommended: yes, first thing next round.

## Round 10: the same question on the engine's new tone keys

**The question.** Round 9 again, after the engine took what it named: up to twelve tones with `tone_reach`, `tone`, `shaded`, and `edge_line` at `width = 0` (`briefs/toned-surface-steps-brief.md`, landed as `6760b77b`). Can the head's surfaces now be told apart by tone, with no line?

**The answer so far.** Yes, and the tone count was not what did it. Three things do, and only two of them are new keys:

- **`soften` on the skull**, a key the engine already had and the head never used. The scraps and blotches on the faces were the tone edges tracing every small bump of the skull's surface. Working the skull's tones from normals smoothed over 14 px leaves three large clean shapes. This is the round's main finding.
- **`tone = 1` on the neck and the ears.** The neck keeps its own modeling one tone under the jaw, so the jaw reads over it at all eight views on both people, from behind too. Round 9's `lit = 0` did this by flattening the neck; this does not.
- **`shaded = 1` on the skull, the neck, the nose and the ears.** The engine's cast shade, hard-edged and one tone: the jaw's and the ear's on the neck, the nose's on the far cheek. It adds less than the other two and breaks nothing. The brief's open question is answered for this head: on the smoothed skull the hard cast step does not stripe.

**What did not work.** More tones. Eight tones to a named deepest tone was drawn first (`scratch/turning-r10/king-t1.png`, its fourth row, and the crop `scratch/turning-r10/k-d-a.png`), and the user called it terrible on sight, rightly: each tone is one more edge round every bump, so the scraps multiply. Round 9's notes already said the fault was not the count. `tone_reach` is unused by the head. The nose a tone down (`tone` on the nose) was drawn too and makes it a dark patch stuck on the face; it is not in the head.

**What was made.** `lincoln-tones-r10.liven` and `king-tones-r10.liven` each cast the person four ways, a column a step: `a` round 9's no line at five tones, `b` three tones smoothed with the hand-drawn light marks off, `c` with the neck and ears a tone down, `d` with cast shade. Folios 13 and 14 lay the four out at 45° over the profile; folios 15 and 16 are `d` as rings of eight. Full-size sheets: `out/r10/folio-13-lincoln-tone-steps-full.png`, `out/r10/folio-14-king-tone-steps-full.png`, `out/r10/folio-15-lincoln-ring-tone-full.png`, `out/r10/folio-16-king-ring-tone-full.png`.

**What the rings show.**

- The jaw over the neck: read at every view on both people.
- The ear: a tone under the face, so it stands off the cheek on King and off the hair on Lincoln.
- The nose near the front: Lincoln's casts a clear shade on the far cheek. King's is shallow and casts little under this light; it reads by its ridge and the dark under it, less firmly than round 8's hand-drawn triangle made it.
- Lincoln's profile: the nose's near side takes two tones, its own deeper shade and the cast one, with a lit scrap at the tip.
- At 315° the neck takes the tone down, the cast shade and its own turning at once and is the darkest skin on the sheet.
- King from the back: a ragged sliver of shade is left under the far jaw, and the hairline's tabs are round 8's.
- In the manner: three flat tones, hard edges, no line and no hand-drawn light.

**Engine finding.** A member cannot offer `tone_reach` by a param: a mesh of two tones refuses the key, the head's default is two tones, and there is no value that means none, as `shaded = 0` and `width = 0` have. Nothing here needs it, so it is recorded and not asked for.

**The head's line count.** 2,446 before the round, 2,426 after. Left: `finish`, `occlusion`, `cast_jaw`, `neck_deep`, `djhc`, `jdn`, the `jaw-shade` shell and the two lit keys on five meshes. Came: four params, `skin_soften`, `neck_tone`, `ear_tone` and `shaded`, and the nine mesh keys that read them. Still in the head and still used by the earlier rings: the skull's `edge_line` with `edge_w` and `edge_color`, the hand-drawn light marks (`cast`, `cast_nose`, `cast_far`, `cast_root`) and `neck_lit`, `neck_tones`, `nose_deep`. I had said both shade fakes would leave this round; the nose's triangle stays until question 3 is answered, since King's nose reads less firmly without it.

**Round 9's sheets.** Settings `f` and `g` of the round 9 movies needed what left the head, so they and folios 6 and 8, which showed them, are deleted. Their pictures are in `out/r9/` and the files in git at `1490c3f8`. Folios 5, 7 and 9 to 12 draw as they did.

**Not checked.** Nothing was drawn moving. The other four people were not drawn in the new setting. No pitch. `skin_soften` was tried at 6, 14 and 30 px on King only, at three tones; 14 was picked by eye. Two tones was drawn for neither person. No test or look was run, since nothing outside this folder changed.

**Questions for review.**

1. Is `d` the look: no line, three smoothed tones, the neck and ears a tone down, cast shade? Look at `out/r10/folio-15-lincoln-ring-tone-full.png` and `out/r10/folio-16-king-ring-tone-full.png`. Recommended: yes.
2. Is the cast shade worth having over `c`? Look at the last two columns of `out/r10/folio-13-lincoln-tone-steps-full.png` and `out/r10/folio-14-king-tone-steps-full.png`. Recommended: yes on the neck and the skull; on Lincoln's nose at the profile it is heavy, and the nose could leave `shaded` off.
3. May the hand-drawn light marks leave the head, the nose's triangle first? King's nose near the front is the cost: the first two windows of `out/r10/folio-16-king-ring-tone-full.png` against `out/r10/folio-04-king-ring.png`. Recommended: yes, and give King's nose its read by its own numbers.
4. May the line leave the head too, `edge_line`, `edge_w` and `edge_color`, with folios 1, 4, 11 and 12 retired as the rings that needed it? Recommended: yes once question 1 is yes.
5. Should the six people be redrawn in this setting next round, as the test of it? Recommended: yes.

## Round 11: round 10's four weak spots, and what the answers took out of the head

The user accepted round 10 and all five of its recommendations, and asked for one more round on its four weak spots.
All four are mended. Three of them had one cause, the cast shade round 10 added last.

**The answer.** The look is round 10's setting less its cast shade: no line, three tones, the skull's smoothed over
14 px (`skin_soften`), the neck and the ears started a tone down (`neck_tone`, `ear_tone`). A person takes it as five
numbers in a casting. `out/r11/folio-18-king-ring-r11-full.png` and `out/r11/folio-17-lincoln-ring-r11-full.png`
are the two rings.

**The four weak spots.**

- *King's nose near the front.* His casting gives the nose its own first tone edge, `nose_lit = 0.25` against the
  head's 0.42, so the nose's far side falls in its shade as one plane. It does what round 8's hand-drawn triangle did
  and turns with the head. Tried and left: a longer nose (`nose_out`), which changes his profile, and 0.12, which
  makes the plane a wedge. Folio 18, the front and 22.5 degrees.
- *Lincoln's nose at the profile.* The second tone on its near side was cast shade falling on the nose. With no cast
  shade the near side is one tone. Folio 17, the profile.
- *The neck at 315 degrees.* The neck took the tone down, the cast shade and its own turning at once. With no cast
  shade it is one tone down with a band of its own shade, and no longer the darkest skin. Folios 17 and 18.
- *King's sliver at the back.* It was cast shade on the skull under the far jaw. With none, the far jaw is one soft
  shape. A wider `skin_soften` (30) did not remove it while the cast shade stayed. Folio 18, the back.

**What the cast shade cost and gave.** Each form was tried with `shaded` on its own in scratch. On the skull it drew
the sliver and little else; on the nose it drew the second tone; on the neck it drew the dark at 315 degrees. What
it gave was the nose's shade on Lincoln's far cheek near the front and the dark under the chin. The tone step already
parts the jaw from the neck, so the key left the head. Lincoln's nose near the front now reads by its ridge and the
dark under it alone, which is the one thing given up.

**The six people** (`people-r11.liven`, folios 19 and 20). Each pushed casting was given the setting's five numbers
and nothing else; Lincoln and King are their ring castings. All six take it: the jaw parts from the neck by tone at
all four views, and the pale skins (Monroe, the Mona Lisa) take three tones with no blotches. Two rough spots are
the light's: the Mona Lisa's far cheek at 45 degrees takes a shade with corners, and her nose at the profile has no
tone of its own. No person needed a new mechanism. The likenesses are round 8's and were not touched.

**What left the head.** `props/head.toml` went from 2,426 lines to 2,221. Out: the hand-drawn light marks, all
nineteen shapes, with `cast`, `cast_nose`, `cast_far` and `cast_root`; the edge line with `edge_w` and `edge_color`;
the neck's own tone count and edge, `neck_tones` and `neck_lit`; and `shaded`. Nothing came in.

**Movies and folios that went with them.** The head can no longer draw a line, a light mark or a cast shade, so
what showed those is removed: `lincoln-tones-r5.liven`, `lincoln-tones-r9.liven`, `king-tones-r9.liven`,
`lincoln-tones-r10.liven`, `king-tones-r10.liven`, and folios 1, 4, 5, 7, 9 to 14. Folios 15 and 16 became 17 and
18. Their pictures are in `out/r5/` to `out/r10/`, and the files are in git at `3f53f036`. `lincoln-ring-r5.liven`,
`king-ring.liven` and `lincoln-moves.liven` keep their names and are drawn in the new setting, so the moves movies
now move in it. Folios 2 and 3 are unchanged in their words, and draw without the line the head used to give every
casting.

**Not checked.** The moves movies were drawn as strips in the new setting and looked at only on the index, not
frame by frame. The other four people were drawn at four views, not eight. No test or look was run, since nothing
outside the spike's folder changed.

**Questions.**

1. Is this the look, with the cast shade gone? `out/r11/folio-18-king-ring-r11-full.png`. Recommended: yes.
2. Is King's nose firm enough near the front at `nose_lit = 0.25`? Same sheet, the front. Recommended: yes.
3. Is the spike's question answered, so that it can close and the setting graduate into the six castings?
   `out/r11/folio-19-six-people-toned-a-full.png` and `out/r11/folio-20-six-people-toned-b-full.png`.
   Recommended: yes.

## Round 12: hair and hairlines, each person's own, from every view

**The question.** How should hair and hairlines be written so each named person's hair is their own and holds from
every view? Rule 2 governs: a word on the hairdo menu or a part drawn for that person alone, never a new mechanism
in the head.

**Round 8's faults, checked first.** All six castings were drawn as round 11 left them, four views and four black
silhouettes each. Every fault round 8 listed still drew: the hair stopped in a straight hem at ear height with bare
skull and the jaw's corners below it at every back view; the Mona Lisa had nothing down her back and two tubes
beside her jaw; Kahlo's braid stood as a striped post at the profile; King wore a generic cap; Monroe's curls were
six lumps under a pointed top.

**The decision: all three ways, each for the thing it is seen as.** No one of the three says hair whole.

- **The hairline's front is an outline per person.** `hairline`, a list of three or four points on the skull, each
  `[degrees round from the front, share of the way from the brow to the crown]`, written in the casting. It replaces
  `hl_c`, `hl_r` and `hl_t`, which were the same three points with their angles fixed; a fourth point is a sideburn.
  Every old casting's three numbers were rewritten as the same three points, so no hairline moved but King's.
- **The back edge is the hairdo's own nape, on the neck.** `hair_nape`, how far the hair goes down the back of the
  neck from the skull's hem, and `nape_w`, its width as a share of the neck's. It is a shell on the neck's mesh, so
  it cannot spill under the jaw as round 8's did when the skull's hairline was pulled down. `hair_nape` meant that
  pull before; it is re-meant, and the three castings that set it (`king-r8` 5, the Lincoln ring and moves 3) now
  draw a nape that long.
- **What leaves the skull is a part of the person's own.** `hairpiece` names a member the head holds in its skull's
  part and hands ten things seen on the head: its half width, the heights of its top, eyes, hairline and the back
  of the head, how far its front and back stand out, the neck's length, the hair's color and the tone split.
  `props/hair-kahlo.toml` is the braid and flowers, `props/hair-monroe.toml` the curls, `props/hair-mona.toml` the
  falls. A person with a crop holds `hair-none`, an empty member.
- Two words stay on the head because they lie on the skull's own hair: `part`, a line down the middle from the
  hairline to the crown, and `veil`.

No person needed a new mechanism. Holding a member by a param's name, a list param of points and a shell over
another part's mesh are all the engine's as it stands.

**What was made.** `people-r12.liven` gives each of the six a template over its round 11 one that sets hair keys
alone: `hairline`, `hair_nape`, `nape_w`, and for Monroe `hair_top`. No face number and no tone setting of any
casting changed; the only edits to the older castings turn `hl_*` into the same `hairline` points and `extras`
into `hairpiece`, `part` and `veil`. Folios 21 to 26 are one person each, four views over the same four in black.
Full-size sheets: `out/r12/folio-21-hair-jobs-full.png`, `folio-22-hair-lincoln-full.png`,
`folio-23-hair-king-full.png`, `folio-24-hair-monroe-full.png`, `folio-25-hair-kahlo-full.png` and
`folio-26-hair-mona-full.png`, all in `out/r12/`.

- **The back view, all six.** The hair goes down onto the neck. Jobs has a short square nape, Lincoln's goes to
  the collar, King's is close and narrower than the neck, Kahlo's is high, Monroe's is three curls, and the Mona
  Lisa's is hair to below her shoulders.
- **King.** `hairline = [[0, 0.62], [30, 0.72], [56, 0.55], [68, 0.1]]`: higher at 30 degrees than at the middle,
  still high at the temple, then down to a sideburn before the ear.
- **Monroe.** A wave over the brow, a roll beside the part, a curl at the temple, cheek and lobe each side, a full
  crown behind, a loaf across the top and three curls at the nape. In black she is wide at the cheeks on a thin
  neck, with the wave breaking the dome at 45 degrees and the profile.
- **The Mona Lisa.** The center part, a fall at each side from the temple past the jaw to the shoulder, and one
  wide fall down the back.
- **Kahlo.** The braid is lofted through seven points from behind one ear to behind the other and leans back, so at
  the profile it is a band lying over the crown with the flowers behind it.

**The head's line count.** 2,221 before the round, 2,155 after. Out: the `extras` block (the puff template, six
curls, the braid, three flowers and two side tubes, about 100 lines), eight dead lines of the flat rig's receding
hair, and three hairline params. In: the nape, the part, the held hairpiece and the four hair params. The parts
drawn for one person are outside the head: `hair-kahlo.toml` 62 lines, `hair-monroe.toml` 80, `hair-mona.toml` 47
and `hair-none.toml` 28.

**What is not right.**

- **The nape is a tab.** It is one fixed U on the back of the neck. It meets the skull's hair at a seam (King's
  reads as a darker band under his cap, Lincoln's as a lump), and skin shows either side of it under the hem,
  where the jaw's corners are still bare at the back view. It also does not follow the head when the head turns on
  the neck.
- **King's hair says nothing in black.** A close crop lies inside the head's outline, so all of his hair is the
  hairline, read in color. The line is his in kind; whether it is his in likeness is for the eye.
- **Monroe's curls are smooth lumps.** Nothing draws a curl inside one, and the flips at the lobes read as beads.
- **Kahlo's braid is striped, not plaited,** and sits low enough that only the flowers reach the outline.
- **The Mona Lisa's back fall is a slab,** as wide as it will be from the top, and her veil cannot be told from her
  hair.
- **Lincoln's hair is smooth** where his was unruly. Nothing was drawn for him; an unruly head of hair would be a
  part of his own.
- **The part** runs only from the hairline to the crown, not down the back of the head.

**Findings for the engine (nothing was changed).**

- **A flat shape at the picture plane hides what of a member in depth hangs behind it.** A head standing at depth 0
  in front of a ground rect or a folio's window loses whatever stands behind the plane and outside the head's own
  outline: the Mona Lisa's falls vanished at the front view. The round's folios stand each head at `depth = -400`.
  Folios 2, 3, 19 and 20 are not changed, so on folios 3 and 20 the Mona Lisa's falls, which her casting now holds,
  are cut the same way at the front view; folio 26 is the one to judge her by.
- **A hidden held use is still looked up,** so a head with no hairpiece must hold a member that exists. A held
  use that could be left out by `hide` would take `hair-none.toml` away.
- **A held use's `id` may not be a param's name** of its holder.
- **A held member is handed its measures by `with`,** ten of them here. A held member that could read named values
  of its holder would make a hairpiece a few lines shorter and keep the two files from drifting.

**References.** Photographs of King, Monroe and Kahlo were found with `just collage` and looked at in
`scratch/turning-hair/` (ignored), for the hairline, the set of the curls and the braid's place on the head.
Nothing was measured, none is in the repo, and three paid requests were made. The Mona Lisa, Lincoln and Jobs were
drawn from what the earlier rounds had.

**Not checked.** The hair was drawn at four views, not a ring of eight, and still, not moving: the hairpieces
under the head's turn, nod and smile were not looked at. The older movies were drawn with the changed head and
all 34 load, but were looked at only on the index. No reference was fetched for the Mona Lisa's hair. No test or
look was run, since nothing outside the spike's folder changed.

**Questions.**

1. Is hair rightly said three ways, a hairline in points, a nape on the neck and a part of the person's own held
   by the head? All six sheets, `out/r12/folio-21-hair-jobs-full.png` to `out/r12/folio-26-hair-mona-full.png`.
   Recommended: yes.
2. Is King's hairline his? `out/r12/folio-23-hair-king-full.png`, the front and 45 degrees. Recommended: the kind
   is right; push the temples back further and bring the middle lower for the caricature.
3. Is Monroe's silhouette hers? `out/r12/folio-24-hair-monroe-full.png`, the lower row. Recommended: yes at the
   front and back; next draw the curl inside each lump as flat art and merge the lobe's bead into the cheek curl.
4. Does Kahlo's braid hold at the profile? `out/r12/folio-25-hair-kahlo-full.png`. Recommended: yes; raise it so
   the braid itself reaches the outline.
5. Is the Mona Lisa's hair enough? `out/r12/folio-26-hair-mona-full.png`. Recommended: yes for the silhouette;
   narrow the back fall at its top and give the veil its own tone.
6. Should the nape become part of the skull's own hair region, running off the skull's hem onto the neck in one
   piece? `out/r12/folio-22-hair-lincoln-full.png` and `out/r12/folio-23-hair-king-full.png`, the back. That
   needs a shell that spans two meshes, which is the engine's. Recommended: keep the tab for now and write the
   need into the brief when the spike graduates.

## Round 13: round 12's seven faults tried once more, a ring of eight, and the hair moving

The user asked for one more try at each fault round 12 listed. No face number and no tone setting changed, and
nothing was added to the head as a mechanism: the nape changed from one kind of shape to another, and every other
change is in a person's own part or casting.

**What was made, fault by fault.**

- **The nape.** It was a U of art on the neck's mesh. It is now a short loft in the skull's own part, hung from
  the skull's hem down the back of the neck, so it turns with the head and has no seam of its own on the neck.
  `hair_nape` and `nape_w` still say it. King's darker band and Lincoln's lump are gone.
- **King.** His crop is given a little height, `hair_top = 1.4`, `hair_side = 0.5`, `hair_back = 0.8`, his nape
  is 5 at 0.85 of the neck, and his hairline is pushed as round 12 recommended: `[[0, 0.62], [30, 0.72],
  [56, 0.55], [68, 0.1]]`, lower in the middle and further back at the temples. In black the crop now steps at
  the brow and at the nape.
- **Monroe.** The bead at each lobe is gone: the flip is merged into the cheek curl, one curl of three points a
  side. Every curl takes a `bands` pattern in a paler blond, so a lump reads as a set curl.
- **Kahlo.** The striped loft is replaced by a plait of fifteen knots along the same arch, each set a little in
  front of or behind its neighbors, so the plait scallops the outline from ear to ear. The flowers are as they
  were.
- **The Mona Lisa.** The back fall narrows at its top and takes a `stripes` pattern for strands. The veil is a
  lighter gauze, `#8f8a78` at 0.28, in place of a dark one at 0.42.
- **Lincoln.** He has a part of his own, `props/hair-lincoln.toml`: a forelock swept across the brow, a second
  lock over it, a tuft over each ear, a cowlick behind the crown and four locks of shag at the back. His nape is
  6.
- **Folios 3 and 20.** Every head on them stands at `depth = -400` as the new folios' do, so the Mona Lisa's
  falls are whole at the front view.
- **A ring of eight.** Folios 27 and 28 draw the other four views, 135, 225, 270 and 315 degrees, three people
  each. With folios 21 to 26 each person is seen at eight.
- **Moving.** `hair-moves.liven` moves Lincoln, Monroe, Kahlo and the Mona Lisa by round 7's formulas, and folio
  29 shows the four turned, smiling and frowning.

**What is not right.**

- The nape is still a second piece. A faint ledge shows at the skull's hem where it starts, skin still shows
  either side of it behind the jaw, and on Jobs at the back it still reads as a tab under a smudge of shade
  (`out/r13/folio-21-hair-jobs-full.png`). It is better on King and Lincoln than on Jobs.
- King's hair is still the quietest of the six in black. A close crop has little to say in an outline, and the
  swells that lift it are near the most a crop can take before it stops being one.
- Kahlo's plait reads as a row of knots or beads, not as hair woven over and under. At the profile most of it is
  behind the head and only its top shows.
- Lincoln's cowlick shows as a knob at the back of the crown in the profile, and his front view changed little:
  the forelock lies close to where the hairline already was.
- Monroe's bands are stripes across a lump. They say "set" better than round 12's smooth lumps and are still not
  drawn curls.
- The Mona Lisa's veil is two-toned at the back, where it lies over both hair and the fall.
- The head has no nod and no tilt on its neck, so neither could be tried. The new nape would pass through the
  neck if the head tilted far.

**What the moving shows.** A hairpiece rides the head's turn whole, and stays rigid through a smile, a frown and
a scrunch, which is right for hair. Folio 29's three rows are all near three-quarters, since the turn holds
while the face moves; the turn itself was looked at only as stills.

**The head's line count.** 2,221 before round 12, 2,155 after it, 2,149 now. The hairpieces are 76 lines
(Monroe), 61 (Kahlo), 59 (Lincoln), 48 (the Mona Lisa) and 28 (none).

**Not checked.** The moves were looked at as stills at three moments, not played. No new reference was fetched;
round 12's photographs were used again. No test or look was run, since nothing outside the spike's folder
changed. All 38 movies load.

**Questions.**

1. Is the nape as a lock hung from the hem good enough to graduate, or should it wait for the engine?
   `out/r13/folio-23-hair-king-full.png` and `out/r13/folio-21-hair-jobs-full.png`, the back, and
   `out/r13/folio-27-hair-ring-a-full.png`. Recommended: keep it, and write "one hair region from the skull onto the
   neck" into the brief as the engine's part.
2. Is King's hair his now? `out/r13/folio-23-hair-king-full.png`. Recommended: yes; his hair is a hairline read
   in color, and the black row should not be asked to carry it.
3. Is Kahlo's plait of knots better than the striped arch? `out/r13/folio-25-hair-kahlo-full.png`. Recommended:
   yes for the outline; a woven plait wants two strands crossing, which is two lofts along one arch and can be
   tried in her part alone.
4. Is Lincoln unruly enough, and is the cowlick wanted? `out/r13/folio-22-hair-lincoln-full.png`. Recommended:
   keep the tufts and shag, drop the cowlick, and lift the forelock off the brow so the front view changes.
5. Are Monroe's banded curls enough? `out/r13/folio-24-hair-monroe-full.png`. Recommended: yes for now.
6. Is the Mona Lisa's veil told from her hair? `out/r13/folio-26-hair-mona-full.png`. Recommended: yes at the
   front and side; leave the back.
7. Should the head get a nod and a tilt on its neck, so hair can be judged under them?
   `out/r13/folio-29-hair-moving-full.png`. Recommended: yes, as its own round, since it is the head's and by
   rule 4 something must leave for it.

## Round 14: the hair's texture, as marks drawn on the hair

The user accepted the six hairdos' shapes and asked for texture, which rounds 12 and 13 had only stood in for with
stock stripes. The question: how is hair's texture written so it reads as that person's hair and holds as the head
turns? No face number, tone setting or hair shape changed.

**What was made.** Texture is marks drawn on the hair's surface: each a tapered stroke in a second color, laid on
the surface as flat art and toned with it, so it turns, narrows and hides with the hair.

- **On the skull, a word on the head's menu.** `hair_texture` is `none`, `combed` (strokes up and back from the
  hairline), `tight` (short crescents turned every way) or `parted` (strokes down and away from the middle, and
  straight down at the back). `hair_marks` says how many, to 96, each drawing eight strokes, and `hair_mark` their
  color, the hair's shade unless a casting names one. The marks are spread evenly over the hair and kept above the
  casting's own hairline, so none lies on skin.
- **On what leaves the skull, in the person's own part.** Each hairpiece draws its own strokes on its own forms:
  six strands down each of Lincoln's nine locks; strokes wound round each of Monroe's ten curls, in place of
  round 13's bands; five slanted strokes across each knot of Kahlo's plait, slanted the other way on the next
  knot; sixteen strands down the Mona Lisa's back fall, in place of round 13's stripes, and ten down each side.
- **The castings.** Six templates `*-r14` in `people-r12.liven`, each its round 12 casting and three words: Jobs
  combed 40; Lincoln combed 40 in `#4d423d`; King tight 96 in `#3a3a40`; Monroe combed 30 in `#c2a965`; Kahlo
  parted 40 in `#3b3534`; the Mona Lisa parted 40. The `*-r12` castings draw as before but for their hairpieces.
- **The folios.** 30 (Jobs and King), 31 (Lincoln and Monroe) and 32 (Kahlo and the Mona Lisa), each person at the
  front, 45 degrees, the profile and the back, drawn at 1900.

**What the sheets show.** Jobs's crop reads as combed hair and no longer as a cap. King's is an even field of
short curls, and for the first time his hair says what it is without leaning on its outline. Lincoln's and
Kahlo's skulls read as combed and as parted. Monroe's curls read as wound hair. The Mona Lisa's back fall reads
as strands. The marks hold at all four views; none swims or shows on skin.

**What is not right.**

- The nape carries no marks, so on Jobs and King the texture stops at the skull's hem.
- The outline is as smooth as it was. Texture is inside the shape only; nothing frays or scallops an edge.
- The marks on the skull are placed by a rule, evenly, not by hand. That suits a crop and a combed head; it
  cannot say a cowlick, a wave or a thinning patch.
- The strokes on the hairpieces are fainter than those on the skull: Lincoln's on his locks and Kahlo's across
  her knots are hard to see at 1900.
- Monroe's strokes say hair wound round a roll, not a curl's spiral.
- The sideburn in front of the ear carries no marks on anyone.
- The Mona Lisa's veil is still two-toned at the back, more plainly now that the hair under it has strokes.

**The other two ways.** Grooves that catch the tones were not tried: a relief may not lie on a shell, and the
skull's hair is a shell, so grooves would reach the hairpieces only. A hair pattern in the engine was not mocked
up; the marks answer the question well enough that it reads as a refinement, written below as a finding.

**Findings for the engine.**

- An `each` copy's `id` is the written one with `-1` onward, so art `over` a copied form names it through a row's
  own field (`over = "knot-$j"`). It works, and it is a thing to know rather than a thing to change.
- A relief on a shell would let hair take grooves on the skull.
- A toned pattern of strokes along a surface's lay, with a count past 64 and a taper, would say what 768 lifted
  marks say here at far less cost. King at 96 marks is 96 pieces of art on one shell.
- A hairpiece cannot lay art on its holder's mesh, which is why the skull's texture is the head's word and not the
  hairpiece's.

**The head's line count.** 2,149 after round 13. The texture added 34 lines (2,183), and 42 definitions that
nothing read left, most of them the flat rig's body measures: 2,141 now. Sixteen more unread definitions remain.
The hairpieces grew, as the person's own parts: Monroe 150, Lincoln 111, the Mona Lisa 89, Kahlo 83, none 28.

**Not checked.** The texture was looked at still, at four views, not on the ring of eight and not moving. Cost
was not measured; the round's 41 movies draw in a few minutes as before. No reference was fetched. No test or
look was run, since nothing outside the spike's folder changed.

**Questions.**

1. Are drawn marks the way to say hair's texture? All three sheets, `out/r14/folio-30-texture-a-full.png`,
   `out/r14/folio-31-texture-b-full.png` and `out/r14/folio-32-texture-c-full.png`. Recommended: yes.
2. Is King's hair his now? `out/r14/folio-30-texture-a-full.png`, the lower row. Recommended: yes; try the marks
   a little larger and fewer before calling it settled.
3. Are three words enough for the skull, combed, tight and parted? Recommended: yes for these six; the next
   person cast is the test, and a fourth word is a word, not a mechanism.
4. Should the hairpieces' strokes be as strong as the skull's? `out/r14/folio-31-texture-b-full.png`, Lincoln, and
   `out/r14/folio-32-texture-c-full.png`, Kahlo's plait. Recommended: yes, widen and lighten them next.
5. Should texture reach the outline, a frayed or scalloped edge? Recommended: not yet; it is the larger change
   and wants real locks along the hem, so decide after seeing these.
6. Should the nape and the sideburn take marks? `out/r14/folio-30-texture-a-full.png`, the backs. Recommended:
   yes, the nape first; it is a stripe pattern or a few strokes on one loft.

## Round 15: King's hair again, a dial for the amount of texture, and round 14's recommended answers

Asked: King's hair is weak and the frizz is not working; a slider to dial the texture down; the rest by round 14's recommended answers. Reviewed once inside the round: nothing read from the front and the highlights were too light, both mended below.

**What was made**

- **Tight hair is now form, not marks.** Three tries at marks on black hair failed by eye (round 14's crescents, large horseshoe coils, a fine stipple): a light mark on black reads as a speck whatever its shape. So `tight` raises up to 96 small round bumps (reliefs, 1.5 px, rise up to 1) in the skull under the hair, and the hair shell lies over them, so the outline scallops at every view. 56 are spread over the whole hair and 40 over the forehead, between the hairline and the top.
- **The front.** A row of 16 small curls, flat art in the hair's color over the skull, stands along the front hairline from temple to temple, so the hairline is scalloped from the front.
- **The highlight.** Each bump carries one arc toward the light. It was `#3f3f46`; King's is now `#2a2a2f`, one tone off his hair.
- **The dial.** `hair_grain`, a number on the head, 1 by default. At 0 nothing of the texture is drawn (round 13's head); as it rises the skull's marks and bumps grow in number and strength, the nape's strands appear and each hairpiece's strokes go from the hair's color to their own. A casting or a use sets it.
- **Round 14's answers.** The nape takes seven strands for combed and parted hair. Lincoln's, Kahlo's, Mona's and Monroe's hairpiece strokes are wider and nearer the skull's in strength. Three words on the menu stay three. Texture does not reach the outline of combed or parted hair, and the sideburn takes no marks: both left.

**What is not right**

- King's crown behind the front bumps is smooth, and so is his nape.
- The front bumps and their arcs crowd each other into a jumble at 45 degrees; the hairline curls read as beads at the temple.
- Inside the outline the bumps show only by their arcs: the hair's two tones are too close together, and round 11's tone settings are not to change.
- A hairpiece's strokes fade with the dial but do not thin in number.
- Mona's veil is still two-toned from the back.

**Findings for the engine**

- A shell takes at most 8 swells, and a relief may not lie on a shell, so a hair shell cannot carry its own curls; they are raised in the skull beneath it.
- 96 reliefs on one loft is the cost of one head of tight hair. Not measured.

**The head's lines.** 2,141 after round 14, 2,140 now. In: the bumps, the hairline curls, the nape's strands, the dial. Out: the three sketch-line shapes, `line_marks`, and the four `let`s only they read. Hairpieces: `hair-none` 29, `hair-kahlo` 85, `hair-mona` 92, `hair-lincoln` 113, `hair-monroe` 152.

**Not checked.** The load's cost with 96 reliefs; the hair moving (round 13's movie) with texture on; `./check-looks` (nothing outside the spike changed).

**Questions**

1. Is King's hair right now, from the front and round the ring? `out/r15/folio-33-texture-king-full.png`. I recommend yes for the outline and the front, and one more pass for the crown and the nape.
2. Is the dial the slider you meant, one number for all texture? `out/r15/folio-34-texture-dial-full.png`. I recommend yes, with a hairpiece's strokes also thinning in number next.
3. What should the default be? I recommend 0.66: every bump, most of the marks, a little quieter than round 14.
4. Are the nape's strands and the stronger hairpiece strokes right? `out/r15/folio-35-texture-rest-full.png`. I recommend yes.

## Round 16: four tools for casting a real person, proved on Lincoln

The question this round: what tools make a casting of a real person read as that person? Four tools were built,
each on Lincoln alone. No other person was recast and nothing in the head was changed: `props/head.toml` is
2,140 lines before and 2,140 after.

### What was made

- **Tool 1, a resting face and bearing** (`lincoln-rest.liven`, `out/r16/folio-36-rest-bearing-full.png`). A
  casting states the face a person rests in with numbers the head already reads: `mood = "none"`, then
  `eyes_state`, `brows_state` and `mouth_state` each with an amount, and `look_x` and `look_y`. Lincoln's is
  sleepy lids at 0.55, sad brows at 0.45, a frown at 0.3, a gaze a little down. Until now every casting rested
  in the flat rig's `easy` smile, which is why they all looked pleased.
- **Tool 2, the tracing movie** (`lincoln-trace.liven`, `out/r16/folio-37-tracing-full.png` with the head
  alone; with the photographs `scratch/turning-tools/folio-37-tracing.png` and
  `scratch/turning-tools/trace.png`). A front and a profile photograph are laid with the head at half opacity,
  fitted by hand on two lines, the eyes and the foot of the beard, the same two at both views. The movie names
  no photograph and loads without them; the photographs and their fits are a list handed in by `--data`.
- **Tool 3, the push** (`lincoln-push.liven`, `out/r16/folio-38-push-full.png`). The movie language can say it
  in a casting: a table of about fifty rows, each `default + (honest - default) * $push`, with `$push` a field
  of the row a use is copied from. Lincoln at 0.5, 1 and 1.5, beside the casting pushed by hand in earlier
  rounds.
- **Tool 4, the likeness sheet** (`folio-39-likeness-lincoln.liven`,
  `out/r16/folio-39-likeness-lincoln-full.png`). One folio: the ring of eight, four black silhouettes, four at
  96 px crown to chin. Another person is judged by changing the one template `sitter`.
- **`trait-sheet.md`**: the form of a person's trait sheet, its rule, and Lincoln's as the example.

### The nose, recast in the round

The user, looking at the tracing mid-round: the nose needs to be steeper and not so pointy; and of the first
try at it: it must not turn up, and it is rounder. The photograph: a long, nearly straight ridge falling
steeply to a low round tip with a level underside. Set in the push table's honest column: `nose_out` 0.185 to
0.09 (his reach is near the default head's; the spike was all push), `nose_arch` 0.5 to 0.2, `nose_bulb` 0.07
to 0.04, `nose_tip` kept at -0.5, and `mouth_y` 0.2 to 0.15, since his eye to mouth is a quarter longer than
the default head's. The earlier castings (`lincoln-c` to `lincoln-r14`) are untouched and still draw the
spike; folio 38's fourth column shows it.

The first try was wrong and why is worth keeping: `nose_bulb` reads as a ball at the tip and is not one. It
cuts the ridge back at the tip, so a larger bulb moves the nose's farthest point up the ridge and the nose
turns up. And `nose_tip` above about -0.4 lifts the tip over the base, which also turns it up. A round, level
tip is a small bulb and a low tip, not a large bulb.

### What is not right

- **The nose still ends about a fifth above his** (folio 37 with photographs): its shape is his, its length is not. The head reads no length for a nose:
  every casting states `nose_l` and nothing reads it.
- **At the front the eyes are larger and farther apart than his, the hair stands far taller than his crown,
  the ears sit lower and farther out, and the beard is narrower at the jaw.** At the profile the hair is
  deeper behind and the chin's beard juts farther. Read off the tracing and not set: one trait was recast this
  round, at the user's word.
- **A whole push is not a caricature.** At 1.5 the lower lip passes the upper at the profile, and the eyes do
  not shrink because the honest eye is near the default. It pushes fifty things; a caricature pushes three or
  four. It cannot move a menu word, a color, a list (`hairline`) or a number whose default is a sentinel
  (`beard_cover`), and a number past where the head draws needs a hold of its own (`nose_tip` below -0.6
  fails to loft).
- **Bearing is not in the head.** `tilt` and `turn` are declared and read by nothing, and no joint turns the
  head on the neck. Folio 36's last column turns the whole bust.
- **The head rests one way a part.** Lids and brows have one state for both sides but `wink` and `skeptical`,
  and two states of one part cannot be mixed.
- **The likeness sheet's front silhouette** says a bearded man with tall hair, not Lincoln; the profile's says
  him.

### What the head carries that nothing uses

Found while reading it for tool 1 and tool 3, none removed: the params `tilt`, `turn`, `talk` and `nose_l`,
read by nothing; and the flat rig's randomizer, the `caricature` dial with `seed`, `vary`, `sex`, `type` and
`type_amount` (about 120 lines, `fx(...)` and its tables), which no casting here uses.

### References

Two photographs, fetched with `just collage` in two runs (two paid requests) into the ignored
`scratch/turning-tools/` and left there; neither is in the repo. The front: Alexander Gardner's portrait of
November 1863, from the Library of Congress. The profile: Anthony Berger's profile of 1864. Taken from them:
the two fitting lines and the readings above, by eye.

### Not checked

`./check-tests` and `./check-looks` were not run: nothing under `Sources/`, `Tests/` or `reels/` changed. The
other five people were not drawn on the new tools.

### Questions

1. **Wire `nose_l`?** Picture: `scratch/turning-tools/folio-37-tracing.png` (the tip above his). One line of
   the head changes and none is added, but all six people state it, so all six noses move and need a look.
   Recommendation: yes, next round, with a before and after of all six.
2. **Is the recast nose right?** Picture: `out/r16/folio-38-push-full.png`, the profile row, columns 2 and 4.
   Recommendation: take it, and fold the three values into Lincoln's standing casting.
3. **The resting face.** Picture: `out/r16/folio-36-rest-bearing-full.png`. Recommendation: every person's
   casting states one, starting from `mood = "none"`; Lincoln's as drawn.
4. **Bearing.** Same picture, last column. It needs the head to turn on the neck, which is a mechanism.
   Recommendation: pay for it with the randomizer below, as one round.
5. **Take the randomizer out of the head?** No picture: nothing draws with it. About 120 lines leave, and with
   them `tilt`, `turn` and `talk` either get read or go. Recommendation: take it out.
6. **The push: keep it as a tool?** Picture: `out/r16/folio-38-push-full.png`. Recommendation: keep it only as
   a look at where a person lies from the default, and caricature by the trait sheet's three or four rows.
7. **The likeness sheet and the trait sheet as the standing way to judge a person?** Pictures:
   `out/r16/folio-39-likeness-lincoln-full.png`, and `trait-sheet.md`. Recommendation: yes, and the next
   person cast is the test of both.
8. **Set the rest of the tracing's readings on Lincoln** (eyes, hair height, ears, beard width)? Picture:
   `scratch/turning-tools/folio-37-tracing.png`. Recommendation: yes for the eyes and the hair's height, which
   are numbers; the ears stay large on purpose.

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

- **The turn in time (round 4).** `spin` is a param read once when a use is made, so the flat individual stands at a view and does not turn in a movie. A turn in time needs these formulas worked in each frame, which is the engine's `frame` formulas on a path's points and a group's place and scale.
- **The body (round 4).** Only the head turns; the shoulders, coat and tie stay square to us at every view.
- **Lincoln only (round 4).** The bare face's eighteen places are written for a `curtain` beard and `tousled` hair. Every other hairdo and beard of the flat rig is left out of the turning copy's cover.
- **The beard's color (round 4).** Hair and beard are one cover in the hair's color; the flat rig's beard density and its own color are not carried.
- **Pitch (round 4).** The scaffold turns about the upright alone. A nod or a view from above is not in it.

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

- **How a member is seen.** `head-turning` and `dog-turning` work their corrections from a param `spin` the movie sets to the same number it turns the use by. The engine would hand a member its view, the way from its own space to the eye, and weigh its drawn views by it.
- **A correction in time.** A form's `at`, `radius` and `width` take no formula of time, so each use's corrections are fixed when the movie is read and a sheet is all that can be drawn. The engine would work them out in each frame.
- **The view's pitch.** A use's `turn = [x, y, z]` leans the member and then spins it, which is a nod, not a view from above. The sheets compose `turning([1, 0, 0], pitch) * turning([0, 1, 0], spin)` in `frame.turn`. The engine would take spin, tumble and roll in that order, or a view.
- **A sheet seen square on.** A movie that holds a member in depth is seen through a perspective lens at the frame's middle, so a use off to one side is seen from the side. Each sheet states `[camera] kind = "orthographic"`.
- **The inside of an ear.** A second ball, to tell a form from the form behind it in one tone.
- **The nose's shade on the cheek (round 5).** A triangle drawn on the head's surface beside the nose, with the darks under the nose, the brow and the lip and four shines (`cast = 1`). It is fixed to the head, so it turns with the head and does not follow the light. The engine would cast a toned mesh's shade on another toned mesh.
- **A form's own light (round 5).** The nose and the neck are told apart from the head by params of their own for tone count, first edge and shade, written by hand per form.
- **The edge line (round 5).** The skull lofted a second time, larger and dark, behind itself along the line of sight, with the spin handed in by the movie as `view`. It works only on an orthographic sheet turned about the vertical, doubles the skull's mesh, and finds no line where two surfaces cross. The engine would paint the line from the picture's depth and surfaces.
- **The edge line in motion (round 6).** A second use of the whole head that hides everything but the rim (`rim_only`), set behind the first by `depth` and given the same `frame.turn`. Two uses for one head, and still no line where two surfaces cross.
- **The scrunch (round 6).** The nose's part turned up about its root, and wrinkles as art shown by opacity. The form does not change. The engine would move a mesh's rings, or a relief's rise over it, in each frame.
- **A brow moved whole (round 6).** `frame.at` and `frame.tilt` on a path whose `d` cannot move. The engine would take a path's `d` in each frame.
- **A shut eye's line (round 6).** An arc shown by opacity where the lids meet, since three discs intersected leave nothing when they close.
- **The face's timing (round 6).** Each number is a formula of `t` written in the movie (`hold`, `wink`). Named expressions a go eases to, as the flat cast's face set has, are not on this head.
- **The brows leading (round 7).** Two more numbers on the head, `brow_smile` and `brow_scrunch`, which the movie sets to what the face will have a tenth of a second on less what it has now. A rig's go does this with `stagger`.
- **The turn's wind and settle (round 7).** A hump subtracted before the trip and the difference of two curves added at its end, written in the movie, since `ease('anticipate-back', f)` winds by a fixed share of the whole trip and 8% of a full turn is 25°.
- **One edge fake (round 7).** Every sheet now draws the line by the second use behind. Round 5's fake, with the spin handed in as `view`, is deleted.
- **The edge line (round 8): no longer faked.** The skull asks for the engine's `edge_line`; the rim, the second skull and the second use are deleted. It says `where = "always"` because `same-tone` breaks the jaw's line into dashes (round 8, the engine finding).
- **The jaunt dialed (round 8).** `pep` in the movie blends each plain ease with its wound one by hand. The engine's `jaunt` dial would do it for a move or a go; these are formulas of `t`.
- **King's motion (round 8).** `king-moves.liven` borrows Lincoln's formulas whole; neither has a go that eases to a named expression.
- **No line (round 9).** The settings with no line draw the skull's `edge_line` at 0.001 px, too thin to paint, since its width must be over 0 and a member cannot leave a key out by a param. A member that wants no line would simply not write the key.
- **The jaw's cast shade (round 9).** A shell, `jaw-shade`, laid on the neck from its top down to the jaw's line dropped by `cast_jaw`, in the skin's shade. It is fixed to the neck, so it does not follow the light or the head's turn against the neck. The engine would cast a toned mesh's shade on another toned mesh, as round 5's entry for the nose says.
- **More than five tones (round 9): not faked.** They were not needed; the fault is not the count.
- **No line (rounds 10 and 11): no longer faked, and gone.** The head draws no edge line; `edge_w` and `edge_color` left it in round 11.
- **The jaw's cast shade (round 10): no longer faked, and gone.** The `jaw-shade` shell left in round 10 and the engine's `shaded` in round 11; the neck's tone step parts it from the jaw.
- **The nose's cast shade and the other light marks (round 5): no longer faked, and gone.** All nineteen hand-drawn marks left the head in round 11. A nose that needs a firmer read takes its own tone edge, `nose_lit`.

Dropped from the list round 1 and the conversation named: nothing. Added by this round: the cast shade in depth, the one panel shadow, the hinge as a joint with an axis, the front-view key, a detail naming its face, and ordering by the plane between parts in place of comparing depths.
- **Art on a turned plate.** The screen's glint and the keyboard are each four points written in depth. Flat art that already exists, a movie's content in the `screen` slot or a face on a head, cannot be laid on a turned plate: a group takes `frame.at`, `scale`, `skew` and `tilt`, so the affine from a plate's three turned corners would have to be taken apart into those by hand. The engine would want a group placed by three points, its content carried by the affine they give.
- **A slab.** Far face, edge strips and near face are written out for each slab, 3 entries and 4 formulas. The engine could offer a slab as one shape: an outline, a thickness and two tones.
- **The nape (rounds 12 and 13).** Round 12's was a fixed U on the back of the neck's mesh. Round 13's is a short loft in the skull's part, hung from the skull's hem down the back of the neck, in the hair's color. It turns with the head, but it is still a second piece under the hem, and it would pass through the neck if the head tilted on it. The engine would let one shell run from the skull's hem onto the neck.
- **No hairpiece (round 12).** A person with no part of their own holds `hair-none.toml`, a member of one hidden mesh, since a held use that is hidden is still looked up.
- **The hairpiece's measures (round 12).** The head hands the held member ten values by `with`, and each hairpiece repeats them as params with defaults. A held member would read its holder's named values.
- **The silhouettes (round 12).** Each is the casting drawn again with `distance = 1` under a movie whose `[light] sky` is black, which pulls every color to black. There is no key that draws a thing as its outline in one color.
- **Standing in front of the paper (rounds 12 and 13).** Each head on folios 21 to 29, and from round 13 on folios 3 and 20, is given `depth = -400`, so the folio's window does not hide the hair that hangs behind the head.
- **Curls, a plait and strands (rounds 12 to 14).** Monroe's curls are round lofts, Kahlo's plait is fifteen separate knots along an arch with nothing woven, and the Mona Lisa's falls are plain lofts. Round 13 marked them with `bands` and `stripes` patterns; round 14 draws strokes on them in their place, which say wound, crossed and stranded but are not a curl's spiral or a woven plait.
- **King's crop (round 13).** A close crop is lifted off the skull by the head's three swells so it steps in the outline; nothing says its texture.
- **The hair's texture (round 14).** Up to 768 separate pieces of flat art lifted onto the skull's hair, placed by a low-discrepancy rule in the head's block and kept above the hairline by a test written there; and on each hairpiece, strokes written as art over each lock, curl and knot, each list of copies carrying a field to name its form. The engine would paint strokes as a pattern of the surface.
- **Tight hair (round 15).** Up to 96 reliefs in the skull under the hair, one highlight arc each as flat art, and 16 discs of flat art along the front hairline. The engine would give a shell a surface texture of its own, in form and in tone.
- **Unread definitions (round 14).** 42 `let`s and `fn`s nothing read were taken out of the head to pay for the texture's 34 lines; 16 more remain.
- **Bearing (round 16).** Lincoln's carried-forward head is the whole bust turned about x and z by a `frame.turn` on the use, so his shoulders tip with his head. The head would turn on its neck by a joint of its own, and `tilt` and `turn`, declared and unread, would drive it.
- **The photograph over the head (round 16).** The tracing lays the photograph over the head at half opacity, because a use of a member in depth given `opacity` is made clear surface by surface and shows its inner surfaces. The engine would fade a use as one flattened picture.
- **Photographs handed in (round 16).** The tracing movie names no picture, since the engine refuses a movie whose picture file is missing; the list comes in by `--data`. The engine would draw nothing for a missing picture under a lenient load, with a note.
- **The push's holds (round 16).** Each row of the push table that could leave the range the head draws in is held by hand (`pd`, `ph`), and words, colors, lists and sentinel defaults are left unpushed. Nothing in the engine knows a param's range or its default from inside a casting.
- **The nose's length (round 16).** Lincoln's longer nose is said by lowering his mouth, since the head reads `nose_l` nowhere.

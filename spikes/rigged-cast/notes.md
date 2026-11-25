# The rigged cast: look sheets

Each sheet is one scene drawn in both styles from the one file, `tooled` as written and `default` with `--style default`: every member of a batch at 240 px going to each of its poses and back and playing each of its gestures, then a row of each at 96, 48 and 24 px, which rest. That the one file loads in both is the contract at work. Draw a sheet with:

```
.build/debug/liven still spikes/rigged-cast/<batch>.liven --strip 0,4.2,4 --out spikes/rigged-cast/out/<batch>-tooled.png
.build/debug/liven still spikes/rigged-cast/<batch>.liven --style default --strip 0,4.2,4 --out spikes/rigged-cast/out/<batch>-default.png
```

`out/` holds the stills each member was looked at by, alone in each pose, and the sheets. Each sheet's own times are given in its section below.

**What the engine could not say: none.** Every member's row of the cast's table in `docs/liven.md` was rigged as written in both styles: each part, slot, pose and gesture is a `[group]`, `[slot]`, `[pose]` or `[gesture]` the engine already reads, and no member needed a key the engine lacks. Two things are each drawing's own rather than gaps: a shape put `in` a socket answers its own `at` in the hand's space, so a scene reads a held thing's place through `at('<use>/hand-right')` in a `frame` formula; and a gesture's accent goes out and comes back, so the clock's hands are parts a scene turns by a `frame` formula or a state.

**For approval:** the five sheets below, each in `out/<batch>-tooled.png` and `out/<batch>-default.png`.

## Containers: `containers.liven`

- **folder.** Tooled: the front pocket, its stitch and its plate are the `flap`, folding down at its foot to `open`; the back with its tab and the cream paper stay, and the `inside` slot is drawn over the paper and under the flap. Default: the spike's tab and amber front, with a steel back behind the front that shows when it folds down; the slot is drawn on the back. `take` bumps the folder up and back. The rest picture of Tooled's folder is as it was, part for part.
- **lock.** The `shackle` is a part at the foot of its right leg: `open` raises it on that leg, still in the body, and swings the left leg clear. `shake` moves the whole lock side to side together, the shackle and each of the body's shapes by its `id` (Tooled's seven rivets by the `id` their copies share). Tooled's lock is as it was at rest; Default's is the spike's.

## Signs: `signs.liven`

Drawn with `--strip 1.2,4.275,4`: the chip lit, all at rest, near the pulse's peak and at the shake's first swing. Each Tooled sign's rest is byte for byte its drawing before the rig (each drawn alone at its height before and after, and `cmp`ed).

- **The stand-in.** `opacity = "$stand_in"` fills as written, with no `=`: `liven still <document> --with stand_in=0` draws the page with its lines and signature gone and its seal kept (`out/document-tooled-stand0.png`).
- **document.** Tooled: the writing and the signature are `content`, the seal and its marks `mark`; `face` lies over the page and its fold, under the content and the seal. Default: the spike's sheet with its three lines all graphite as `content`, and a blue seal at the foot as `mark`, its one signal color, which the small and mark forms keep in place of the spike's blue line.
- **clock.** The hands are two shapes, the `minute` and the `hour`, each a part jointed at the dial's center; the rim, its marks and the face are the `board`, and Tooled's star at the pivot an `id` over them. Default's is the spike's clock with its hands cut into the two parts.
- **arrow, heart.** Every shape is in `mark`, jointed at the box's center, so `pulse` swells the whole sign. Default's arrow is a shaft tile and a head parted by the gap; its heart is a square on its point and two rounds of one paint.
- **check, cross.** The ring is the `board` and the tube the `mark`. Default draws the ring as a graphite round and the strokes as pills of the paint.
- **chip.** The pins, the package, the stitch and the dot are the `board`, the star the `mark`. Tooled's star is sun already at rest, so its `lit` swells it by 1.4 and turns it an eighth; Default's round is paper at rest and the signal color lit.
- **pulse.** A part scales about its joint and a shape about its own place, so where a piece's joint is off the sign's center its pulse carries a `by` of its center times the swell (the document's seal; Default's top, corner and sheet), and the sign swells as one.

## Devices: `devices.liven`

Drawn with `--strip 0.95,4.4,4`: the laptop shutting and shut, typing, and the code window's cursor out; a second of each beside it fills its `screen` with `with = { stand_in = 0 }`.

- **laptop.** Redrawn after the user's reference, a laptop seen from the front: one wide lid with a thin even bezel round a large screen, over a base drawn in perspective, wider toward us, with a dark keyboard, a trackpad and a thin lip under it. Tooled: a bare lid and a cobalt screen with the star as `content`, a bare base, a coal keyboard of cream struck keys, a walnut trackpad and lip. Default: a paper lid, the screen lit `blue` as `content` over graphite glass, a steel base with a graphite keyboard and a paper trackpad, and a steel lip parted from it by the gap. The lid's hidden back is the base's own trapezoid drawn upside down in the lid, so `closed`, the lid folded about the hinge to the base's depth, lays it exactly on the base.
- **code.** The frame, its buttons and the glass are the `case`; the keywords and the rest of each line (and Tooled's prompt) are `content`; the cursor is its own part, which `blink` fades and `stand_in` leaves. `type` bumps the keywords and the words row by row by `stagger` on their `id`s. The glass is `glass`, not `screen`: a slot's name and a shape's `id` share one name space, and the slot is `screen`.

Found while drawing:

- **A gesture cannot move a slot.** A slot is not a part, so a gesture names none (`liven check` refuses it as no part and no shape's `id`), and what a scene puts in a slot stays where the scene put it while the member plays a gesture. A scene that fills the folder's `inside` keeps its content small enough to stay hidden under the flap through `take`'s bump of 10. `docs/liven.md`, "The built-in cast's rigs", says so.
- **The bundle is copied at build.** A scene or a check that reads a carried member reads the copy in `liven_LivenKit.bundle`, so a change to a carried prop file is seen only after `swift build`; `liven still <file>` on the file itself reads it as it stands.

## People: `people.liven`

Drawn with `--strip 0.1,5.5,4`: at rest, mid-wave, on the hips, and mid-step with the eyes shut. A person's arms are written hanging straight down from the shoulder; the rest `tilt`s of `arm-*` and `forearm-*` set its stance, and `hips` sets each arm absolutely, restating rest where rest already is hands on hips.

- **kid.** Tooled: the fixture's port, with its own small and mark forms and the hair's marks and freckles shed below 120 again. Its hands, in its pockets before, now hang at its sides, since a hand in a pocket cannot rise. Default: a graphite head with paper dot eyes, a red shirt, sleeves over graphite forearms, graphite legs.
- **neighbor.** Tooled: the kid's head and shoulders, the arms tubes in the sweater's paint, longer than the kid's so the hands reach the belt; the trousers cut into two legs that start under the sweater, meeting at a seam. Rest is hands on hips; `hips` restates it. Default: a blue sweater, hands on hips, steel trousers.
- **baker.** Tooled: her bob behind her head in the `head` part, her legs starting under the dress's hem, her left hand on her hip and her right hanging. Default: a long green dress with a paper apron; a steel bob was tried and read as a halo, so the apron is what says baker.
- **uncle.** The cane is in `hand-left`, the hand it is drawn in, not `hand-right`: every person waves with `arm-right`, so a cane there would wave with it. His left shoulder turns out 18 and the forearm back 18, so the cane stands upright clear of the trouser leg, drawn after the legs. Default: an amber vest, graphite trousers and a steel cane.
- **robot.** Each arm is one plate swinging whole from the shoulder; the feet are the legs; the antenna is a part in the head. `wave` raises the right arm stiff and tilts the head and antenna. Default: a steel head plate and body, graphite eyes, grille, arms and feet, the antenna's tip and the dial in blue.
- **face.** Everything is in `head`, which `nod` dips; the dots are `eyes`, which `blink` fades; lids, brows and mouth are ids. Default: a round in `$paint` (yellow), graphite dot eyes, short pill brows, one up, and a pill mouth.
- **A hand holds a thing** by a `frame` formula reading `at('<use>/hand-right')`, which answers in the frame's space; a shape put `in` the socket runs its own `at` in the hand's space, so it turns with the hand but reads its written place.

## Animals: `animals.liven`

Drawn with `--strip 0.1,4.5,4`: at rest, alert, mid-flap or mid-wag, and mid-step with the eyes shut. Every animal keeps its deadpan face; its lid and mouth lines are the ids `lids` and `mouth` in `head`.

- **flamingo.** Tooled: the two legs, one path before, are now two tubes turning at the hip; the neck stays a tube up to the `head` part's joint at its top. The wing, three feather lines on the body before, is now a peony piece of its own with the feathers on it, so `flap` lifts it whole: the one visible change. Default: a pink body, neck and head, a paper wing, a graphite beak and steel legs, the far one folded by its rest tilt; the neck is in `head`, so `alert` lifts the whole neck.
- **rooster.** Tooled: the head, one outline with the body before, is cut free as a round over the neck's top, its comb, beak and wattle in it; a line now crosses the neck under the head. The legs and feet are two parts whose tops start under the body, and the tail's three feathers and rib swing at their root. Default: a steel body and head, a red comb and wattle, a paper wing, graphite tail feathers fanned, beak and legs.
- **dog.** Tooled: the far legs, one path before, are `leg-front-far` and `leg-back-far`; the near legs are cut out of the body as `leg-front-near` and `leg-back-near`, each starting under it, their toes in them; the head is cut free over the neck, the ear in `ears`; the tail turns at the rump. Default: steel body, head and near legs, graphite far legs, ear, tail and nose, a red collar.
- **cat.** Tooled: the tail, drawn before the body, swings at its root under it; the head turns at the neck, its eyes a part. Default: a graphite body and head with paper eyes and cut-corner ears, a red collar, and a steel tail standing beside the body, parted by the gap, turning at its foot.

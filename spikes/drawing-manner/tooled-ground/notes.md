# Tooled on a darker ground: the spike's notes

A candidate for Tooled's one look, drawn to be looked at and approved: the shipped cast on a plain dark hide ground, hsb(34, 45, 35), with the paints rebalanced to be bold and bright on it and the light edge drawn a little less bright. These notes say what each sheet draws, the values proposed beside today's, the values tried and why each was left, what the drawings suggest for the two open questions about `hide` and `line`, and what the engine could not do. They are the material the values are approved from: the shipped `Sources/LivenKit/Styles/tooled/style.toml`, the removal of `tooled-night` and the texts that name it are a later arc's.

The cast is not copied or redrawn here. Every sheet names the built-in members, so each is drawn from its shipped file in `Sources/LivenKit/Styles/tooled/props/`.

## The sheets

Each is drawn from `spikes/drawing-manner/` with the checkout's own `liven` (`swift build --product liven`, then `../../.build/debug/liven`), into `spikes/drawing-manner/out/`, which git ignores. Every sheet draws in the candidate by default and in today's look with `--style tooled`, so one file gives both.

| Sheet | What it draws |
|---|---|
| `cast.liven` | all twenty-one built-in members at 240 px, each with its name |
| `sizes.liven` | the same members at 96 px (the full form, named), 48 px (the small form) and 24 px (the mark) |
| `people.liven` | the baker, the kid, the neighbor and the uncle at 560 px and the face at 360, to judge skin, hair and clothes |
| `motion.liven` | `Examples/wobble.liven` drawn through the candidate: the cast moving, each outline redrawn by the hand while it moves, as a strip |

The candidate, today's look for comparison:

```
liven still tooled-ground/cast.liven   --out out/tooled-ground-cast.png
liven still tooled-ground/sizes.liven  --out out/tooled-ground-sizes.png
liven still tooled-ground/people.liven --out out/tooled-ground-people.png
liven still tooled-ground/motion.liven --strip 0,4.5,10 --out out/tooled-ground-motion.png

liven still tooled-ground/cast.liven   --style tooled --out out/tooled-ground-cast-tooled.png
liven still tooled-ground/sizes.liven  --style tooled --out out/tooled-ground-sizes-tooled.png
liven still tooled-ground/people.liven --style tooled --out out/tooled-ground-people-tooled.png
liven still tooled-ground/motion.liven --strip 0,4.5,10 --style tooled --out out/tooled-ground-motion-tooled.png
```

The variants for the open questions, on every sheet (shown for `hide-bright`; `line-light` is the same with its name):

```
liven still tooled-ground/cast.liven   --style tooled-ground/styles/tooled-ground-hide-bright.toml --out out/tooled-ground-cast-hide-bright.png
liven still tooled-ground/sizes.liven  --style tooled-ground/styles/tooled-ground-hide-bright.toml --out out/tooled-ground-sizes-hide-bright.png
liven still tooled-ground/people.liven --style tooled-ground/styles/tooled-ground-hide-bright.toml --out out/tooled-ground-people-hide-bright.png
liven still tooled-ground/motion.liven --strip 0,4.5,10 --style tooled-ground/styles/tooled-ground-hide-bright.toml --out out/tooled-ground-motion-hide-bright.png
```

The values tried before the candidate, on the full forms and the people:

```
liven still tooled-ground/cast.liven   --style tooled-ground/styles/tries/start.toml --out out/tooled-ground-cast-start.png
liven still tooled-ground/people.liven --style tooled-ground/styles/tries/start.toml --out out/tooled-ground-people-start.png
liven still tooled-ground/cast.liven   --style tooled-ground/styles/tries/try-a.toml --out out/tooled-ground-cast-try-a.png
liven still tooled-ground/people.liven --style tooled-ground/styles/tries/try-a.toml --out out/tooled-ground-people-try-a.png
```

## The styles

- `styles/tooled-ground.toml` — the candidate: the shipped style with no `twin`, a plain ground of `#594831`, its own `letter` and `edge`, and the rebalanced palette and edge tones below.
- `styles/tooled-ground-hide-bright.toml` — the candidate with `hide` brightened.
- `styles/tooled-ground-line-light.toml` — the candidate with the cut `line` lightened.
- `styles/tries/start.toml` — the starting values: the shipped palette on the new ground, with the night look's `letter` and `edge`.
- `styles/tries/try-a.toml` — the first rebalance.

## The proposed values

The ground stays `#594831`: nothing in the drawings argued for moving it. Every role keeps its name, so no member's file changes. Contrast is the WCAG ratio of each color against the ground, worked out from the hex values as the brief's table was.

| Role | Today's `tooled` | Proposed | Contrast with `#594831`, today's → proposed |
|---|---|---|---|
| ground | `#d39a55` | `#594831` | |
| `hide` | `#d39a55` | `#d39a55` (as today) | 3.6 → 3.6 |
| `line` | `#55300f` | `#2a1708` | 1.3 → 2.0 |
| `edge` | `#f7dcaa` | `#b48c5a` | 1.3 → 2.9 |
| `letter` | `#55300f` | `#f6efe0` | 1.3 → 7.7 |
| `cobalt` | `#2a55c4` | `#4a78f0` | 1.3 → 2.2 |
| `barn` | `#cf3b2b` | `#ec4a36` | 1.8 → 2.3 |
| `sun` | `#f4c62e` | `#ffd23c` | 5.4 → 6.1 |
| `leaf` | `#2e9457` | `#3cbf6e` | 2.3 → 3.7 |
| `peony` | `#e79ab8` | `#f5a8c8` | 4.1 → 4.7 |
| `cream` | `#f6efe0` | `#fbf4e6` | 7.7 → 8.0 |
| `walnut` | `#8a5630` | `#a65a2c` | 1.4 → 1.7 |
| `coal` | `#33291f` | `#1e1914` | 1.6 → 2.0 |

The shared roles follow their paints as they do today, each dark tone the paint at 70%: `blue` `#4a78f0`, `blue-dark` `#3454a8`, `amber` and `yellow` `#ffd23c`, `amber-dark` `#b3932a`, `red` `#ec4a36`, `green` `#3cbf6e`, `pink` `#f5a8c8`, `white` `#fbf4e6`, `ink` `#1e1914`.

The light edge's tone, by the height a thing is drawn at, each a step below today's:

| Height | Today's `edge_tone` | Proposed |
|---|---|---|
| 240 px | 1.0 | 0.85 |
| 96 px | 0.85 | 0.75 |
| 48 px | 0.7 | 0.65 |
| 24 px | 0.6 | 0.55 |

The light edge's widths and offsets, the line widths, `[label]`, the face and `wobble` stay as shipped.

**What the numbers do not say.** On this ground the saturated paints cannot all reach a high ratio: a bright red or blue is not a light color, and `cobalt` and `barn` at 2.2 and 2.3 read as bold in the drawings because they are saturated, bounded by the dark cut and set beside `hide`. `walnut`, at 1.7, is the lowest; it holds as a warm rust because it always lies inside a dark cut and next to tan. The ratio that matters most is the cut's: at 2.0 a bare outline now reads against the ground, where today's `#55300f` at 1.3 all but vanished.

## The values tried

**The starting values** (`tries/start.toml`): the shipped palette on the new ground, with the night look's cream `letter` and `#9a7448` `edge`. The drawings showed what the brief's table predicted. Bare hide, the ground's own color by day, became a light tan piece on a dark one, so every hide part reads as a filled shape. The cut showed only where it bounded a paint and vanished on the ground side. Coal (the cat's body, the baker's hair, the uncle's trousers, the code and chip screens) sank into the ground, walnut (the neighbor's trousers, the dog's saddle, the uncle's vest) went dull, cobalt held only by its tan neighbors, and the edge barely showed. The cream names read well and were kept.

**The first rebalance** (`tries/try-a.toml`): brighter paints, the cut darkened to `#2a1708`, coal darkened to `#1e1914` so the black parts sit below the ground rather than in it, walnut lightened to `#b8743f`, and the edge brought up to `#c49a62` at the shipped tones. The paints held and the black parts read. Two things were wrong: walnut sat too near hide (1.5 : 1 against it), so the dog's saddle and the neighbor's trousers lost their part, and the edge, at full tone, read as a tan halo beside every thing, the glare the request asked to bring down.

**The candidate**: walnut moved the other way, redder and darker, to `#a65a2c` (2.1 : 1 against hide), and the edge dimmed to `#b48c5a` with each tone a step down. The edge now lifts a thing off the ground without a halo, walnut reads as its own part, and the 24 px marks hold, carried by the dark cut.

## The open questions, as the drawings show them

These are the user's to decide by eye. The variants are drawn on every sheet.

**Whether `hide` moves.** `tooled-ground-hide-bright` brightens it from `#d39a55` to `#e8b46e` (3.6 → 4.7 : 1). The bare parts (the arrow, the check's and cross's discs, the folder, the laptop, every face and hand) lift further off the ground and read a little lighter and cleaner, and the cast as a whole a little louder. Because the people's skin is `hide`, it also pales every person, the baker, the kid and the neighbor most; the brighter hide is the people's skin as well as the bare parts, so moving it moves both. Kept at `#d39a55` the hide stays the warmer, leather color Tooled has always had, and every member's balance of hide against paint is as drawn. Rule 3's "bare hide" now names a tan piece on a dark ground either way; whether the ground wants a role of its own is not something these drawings settle.

**Whether the cut changes color.** `tooled-ground-line-light` lightens `line` from the candidate's `#2a1708` to `#8a5a32`; names are in `letter`, cream, either way. The lighter cut is a mid-brown a little lighter than the ground, so a thing's outline reads as a soft rim, more like a sticker's than a cut. Inside, every feature drawn in the cut on hide (the people's eyes, brows and mouths, the dog's and rooster's marks, the arrow's ticks) loses most of its contrast, brown on tan, and the whole cast reads softer and flatter; the small forms and marks still read, but less crisply. The darker cut keeps every member crisp at every size and is the cut Tooled has always drawn, only darker. A name in `line` cannot be read on this ground in either variant (2.0 or 1.5 : 1), so names stay in `letter`.

## Gaps in the engine

Each is something the spike wanted and the engine could not give, listed rather than worked round.

- **A style file cannot build on another.** A variant that changes one value is a whole copy of the candidate, so the two variants and the two tries each carry every value the candidate does, and a change to the candidate has to be carried into each by hand. A style naming the style it varies, and saying only what differs, would make a variant one line.
- **The dark tones are written out, not worked out.** `blue-dark` and `amber-dark` are each their paint at 70%, a fact of the palette written as a second hex value, so a rebalanced paint needs its dark tone worked out and written beside it.

Nothing else the sheets asked for was refused: every member drew in the candidate at every size, with its name, in motion.

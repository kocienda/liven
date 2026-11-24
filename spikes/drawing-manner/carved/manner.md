# Carved: Liven's drawing manner

Carved is how Liven draws its own things. It is a riff on leather carvings from the 1970s: a mood, never a copy. It is meant to be simple for simple things, iconic when it needs to be, and able to carry detail, such as a portrait, without changing its rules.

The drawings this was settled on are beside this file: `sheet.liven` (eight everyday things), `portraits.liven` (three likenesses) and `wobble.liven` (wobble in motion). `starter.liven` is the file to copy for a new drawing.

## The rules

1. **Every line is a cut.** One dark line (`line`), 6 px on an outline and 4 to 5 px on detail inside it. No second line color, no hairlines, no gradients, no shadows.
2. **An outline has a light edge.** The same outline is drawn first in `edge`, 4 px wide, offset by `[3, 3.5]`, so the cut seems to stand up from the hide. Only the outer outline of a thing gets it, never inner detail.
3. **A part is bare hide or plain paint.** Paint is flat, one color a part. A thing is never all paint: at least one part of it stays bare (`hide`). Two or three paints on one thing is the most.
4. **Texture is tool marks struck in rows.** A mark is a small round-ended bar in `line` (or `cream` or `edge` on a dark paint), repeated with `each` in a row, a ring or a fan. Each mark is struck a little off the last: a few degrees of tilt and a pixel or two of length or place, from `rand`. Marks say hair, fringe, pleats, teeth, flame, ticks and shading. They are never used to bend an outline.
5. **Outlines are true at rest.** Straight sides are straight, corners are even, circles are round, and nothing is tilted for charm. The quirk is in the marks, the proportions and the choice of parts.
6. **Wobble belongs to motion.** While a thing moves, even in a small wiggle, its outline may be redrawn a few times a second, a hand redrawing it, and it is true again when it comes to rest. `wobble` is a value of the style, zero at rest. See "Wobble" below.
7. **A thing carries its name.** Set in capitals in IBM Plex Serif Bold, tracked wide (180), in `letter`, centered under the thing. A scene may leave names off; a sheet, a cast member standing alone and a portrait keep them.
8. **Things are framed by stitches, rings and stars.** A stitch is a dashed line in `line` (or `sun` on a dark paint) just inside an outline. A portrait sits in a stitched oval. The four-point compass star is the manner's one ornament.
9. **Proportions are folk, not exact.** Heads are large, hats are tall, a gear has fat teeth. Simplify to the two or three parts that say what the thing is, then let each be a little generous.

## The palette

| Name | Value | Used for |
|---|---|---|
| `hide` | `#d39a55` | the bare part of every thing, and the day ground |
| `line` | `#55300f` | every cut and every mark |
| `edge` | `#f7dcaa` | the light edge beside an outline; scratches on `coal` |
| `letter` | `#55300f` by day, `#f6efe0` by night | names and titles |
| `cobalt` | `#2a55c4` | paint |
| `barn` | `#cf3b2b` | paint |
| `sun` | `#f4c62e` | paint; buttons, plates, stars |
| `leaf` | `#2e9457` | paint |
| `peony` | `#e79ab8` | paint |
| `cream` | `#f6efe0` | paint; paper, cloth, marks on dark paint |
| `walnut` | `#8a5630` | paint; hair, wood |
| `coal` | `#33291f` | paint; the darkest cloth. Lines on it are scratched in `edge` |

## Two grounds, one drawing

- **Day** (`styles/hide.toml`): a plain warm hide ground. Things read as carved into it.
- **Night** (`styles/night.toml`): Liven's dark dotted ground. The same things read as pieces of hide lying on it.

Nothing in a drawing changes between the two but the ground and `letter`. So a drawing never paints with the ground's color by name; a bare part says `hide`.

## Wobble

Decided, and not yet in the engine: `wobble.liven` fakes it with a list of outline morphs.

- It is one value of the style, the outline's displacement in pixels, so a whole look has one hand. 3 is the value drawn.
- It is zero for a thing at rest and rises with how fast the thing is moving, turning or scaling, so a `fly`, a wiggle or any accent gets it without asking.
- It is stepped: redrawn about eight times a second and held between. Continuous noise reads as jelly.
- It applies to every outline, `rect`, `disc` and `text` included.

## Likenesses

A portrait of a public figure follows the same rules and adds three.

- **The face is deadpan, with a smirk.** Bare hide, drawn with the 4 px line: a lid line over each dot eye, a brow stroke each with one set higher, a short hooked nose, and a mouth that runs flat and turns up at one end. No smile and no rosy cheeks. The head has a jaw and ears; it is not an oval.
- **Likeness is carried by what the person wore and grew**: hat, hair, beard, collar, coat. Lincoln is a stovepipe hat, a jaw beard without a moustache, and a bow tie. Napoleon is a bicorne with a cockade, a forelock and epaulettes. Shakespeare is a high brow, a ruff, a goatee and an earring.
- **The bust sits in a stitched oval**, coat clipped to it, with the name and the dates (italic) beneath. One thing may pass the frame, as Shakespeare's quill does.

## Building a face

A face is botched by placement more often than by drawing. These hold for every head, generic or famous.

- **The features stack in one order, top to bottom, and none overlaps the next:** hair or hat, brows, lids, eyes, nose, mouth, chin. Each has its own band of the face.
- **The eyes sit at the middle of the head's height**, not in its upper third. A bald head or a high brow is empty hide above them.
- **A brow is a short, nearly straight stroke** lying close above its lid, about one line's width of hide between them. Never an arch: an arch over a lid reads as a closed eye or a pair of spectacles.
- **The nose starts at the level of the eyes and ends well below them**, at about two thirds of the way from the eyes to the chin. A nose that ends between the eyes joins the brows into one shape.
- **The mouth sits below the nose with clear hide between**, and a moustache sits where the gap would be, never over the nose's tip.
- **Nothing else is cut into the forehead or the cheeks** unless the likeness needs it, as Lincoln's creases do. A stray arc on a forehead reads as a second mouth and turns the face upside down.
- **A hat is worn, not hung above.** Its brim crosses the forehead and hides the top of the head; hair or a forelock may show below the brim. No hide shows between hat and head.
- **Check a face at the size it is used.** Draw the still and look at it before calling it done: does it read as a face in one glance, right way up?

## People, animals and plants

From the second set of references (a chief, Lincoln in profile, Paul Bunyan, a boy, a bear, a cardinal, a pelican, flamingos, a sunflower, a peony, an ear of corn, a pine).

- **A person stands with attitude.** Wide shoulders, a narrow waist, elbows out, feet apart. The stance says more than the face does.
- **An animal is a silhouette in profile.** One paint or bare hide for the whole body, one small accent of a second color (a beak, a comb, a mask), and a dot for an eye. It has no expression: an animal is emotionless unless a scene asks otherwise.
- **Marks follow the form.** Feathers are barbs off a rib, fur is short ticks along the body, and a wing or a tail is rows laid the way it grows.
- **A plant is built from one part repeated.** A sunflower is one ribbed petal in two rings, corn is a grid of kernels between husk blades, a pine is rows of strokes off a painted trunk. A center is painted and then tooled: rings of struck marks round a bare boss, never scattered dots. Where petals are in two rings, the back ring is bare and the front one painted.
- **A leaf has a rib and barbs.** Grass is a tuft of three blades fanned from a point, never a lone tick.
- **A thin part is a tube.** A leg, a neck or a stem too thin for an outline is one wide cut line with a narrower line of paint down its middle, as the flamingo's neck and legs are. A bare cut line would vanish on the night ground.
- **People differ by hair, clothes and stance, not by face.** The neighbor, the baker, the uncle and the kid share one head and one deadpan face; a moustache, spectacles, freckles or a cowlick is added on top.
- **A profile is a likeness too.** Lincoln is drawn side-on, by his brow, nose, chin beard and hat.
- **A name may run beside its thing**, down the side or along a curve, as well as under it.

## Things at work

From `tries/tech.liven`: code, a laptop, a robot, a chip, an algorithm, building, tools and a process.

- **Code is rows of struck bars.** A keyword is a short bar in one paint and the rest of its line a longer bar in cream, each a little off level, on a coal screen in a bare frame. No real letters: a scene that needs words to be read sets them as `text`.
- **A screen is a painted panel in a bare case.** The compass star stands for whatever is on it.
- **A machine is plates and bolts.** Its parts are rounded rectangles and discs, with pins, keys, rollers and grilles struck as rows of marks. A robot may wear the deadpan face; a laptop, a chip and a press have none.
- **An abstraction is drawn as a thing.** An algorithm is a tree of discs with the path found through it laid as a painted tube; a process is a belt carrying one piece through its three states.
- **A tool is its silhouette**, bare or painted, with a stitch or a few scratches for grip, crossed over another when there are two.

## What Carved does not do

- No gradients, glows, drop shadows, blurs or highlights.
- No all-paint things and no outline-only things.
- No SF Symbols standing in for a drawing.
- No put-on cheer. A thing that is not a creature has no face, so no smiling sun. A person may smirk and never grins. Attitude comes from the stance, as hands on hips do, and warmth from the color, the marks and the proportions.
- No bent or tilted outlines in a still.
- No faces that try to be a likeness by their features.

## Known gaps in the engine

- No `wobble`. It is faked by morphing `d`, which only a `path` can do.
- A prop scaled by its use keeps `stroke_width` and `radius` in frame pixels, so a small use has fat lines. Until that changes, a Carved thing is drawn at the size it is used, or within a group whose `scale` stays near 1.
- An `op` path is refused inside a prop or a group, so a shape with a hole is written as one `evenodd` path.
- The edge is a second copy of the outline. A style-level edge would halve every drawing.

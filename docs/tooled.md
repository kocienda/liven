# Tooled: Liven's drawing manner

Tooled is how Liven draws its own things. It is a riff on tooled leather from the 1970s: a mood, never a copy. It is meant to be simple for simple things, iconic when it needs to be, and able to carry detail, such as a portrait, without changing its rules.

Tooled is in the product as the style folder `tooled/` the engine carries (`docs/liven.md`, "Style folders"): its one look `tooled`, this text as its `manner.md`, and in its `props/` the manner's first cast, the built-in cast members (`docs/liven.md`, "Cast members"): `document`, `folder`, `clock`, `lock`, `file-stack`, `clipboard`, `photo`, `notebook`, `book`, `archive`, `trash`, `rocket`, the fifteen people (`boy`, `girl`, `kid`, `dude`, `gal`, `adult`, `gent`, `lady`, `relative`, `grandpa`, `grandma`, `elder`, `neighbor-man`, `neighbor-woman` and `neighbor`), `rooster`, `dog`, `cat`, `flamingo`, `crow`, `owl`, `hummingbird`, `duck`, `clownfish`, `wallaby`, `rabbit`, `horse`, `frog`, `turtle`, `snake`, `butterfly`, `laptop`, `code`, `robot`, `chip`, `table`, `database`, `cloud`, `arrow`, `check`, `cross`, `heart` and `face`, and the things of a conversation, `chat`, `thought`, `thread`, `envelope`, `bell`, `megaphone`, `microphone`, `handset` and `paper-plane`, and the devices `phone`, `tablet`, `desktop`, `display`, `keyboard`, `mouse`, `watch`, `earbuds`, `headphones`, `speaker` and `server`, the hardware `camera`, `webcam`, `printer`, `router`, `plug`, `memory-stick`, `battery`, `controller` and `goggles`, and the interface `window`, `browser`, `terminal`, `notification`, `text-field`, `button`, `switch`, `progress`, `menu`, `app-tile`, `cursor` and `pointing-hand`, the things of making `braces`, `branch`, `bug`, `wrench`, `hammer`, `gear`, `crate`, `key` and `puzzle`, and the signs of ideas `bulb`, `sparkle`, `brain`, `wand`, `eye`, `target` and `magnifier`, and the signs `plus`, `question`, `warning`, `star`, `flag`, `pin`, `link` and `shield`, each with its full, small and mark forms, and each rigged to the cast's table in `docs/liven.md` ("Rigging a member"), the same names as Default's drawing of it. A new drawing is written as they are, and the assistant is sent this text for a scene in Tooled; a scene whose style has no manner of its own is sent Default's. The drawings the manner was settled on are kept as reference in `spikes/drawing-manner/carved/`: `sheet.liven` (eight everyday things), `portraits.liven` (three likenesses), `wobble.liven` (a bubble the style's wobble redraws in motion, beside one kept true), the sheets under `tries/` (animals, people, things at work, a morning scene) and `tries/small.liven`, the size study. Nothing in Liven reads from the spike; the rules are all here, and the spike may go.

## The rules

1. **Every line is a cut.** One dark line (`line`), 6 px on an outline and 4 to 5 px on detail inside it. A thing whose own parts are narrower than about twice the line, a wrench's jaws and the wall of its ring, is outlined in the fine line, `stroke_width = "fine"`, 3 px: the thing keeps its true shape and the line is made lighter, never the shape made heavier to carry the line. No second line color, no hairlines, no gradients, no shadows.
2. **An outline has a light edge.** The same outline is drawn first in `edge`, 4 px wide, offset by `[3, 3.5]`, so the cut seems to stand up from the hide. `edge = true` on the outer outline's shape draws it, behind every part of its group, at the width and offset the style's `[drawing]` gives for the size it is drawn. Only the outer outline of a thing gets it, never inner detail.
3. **A part is bare hide or plain paint.** Paint is flat, one color a part. A thing is never all paint: at least one part of it stays bare (`hide`), a tan piece that reads lighter than the dark ground it lies on. Two or three paints on one thing is the most. A person's skin, in either of its two tones, stands for its bare part: a person paints its face, hands and bare limbs with its skin and may wear paint everywhere else (see "People, animals and plants").
4. **Texture is tool marks struck in rows.** A mark is a small round-ended bar in `line` (or `cream` on a dark paint), repeated with `each` in a row, a ring or a fan. Each mark is struck a little off the last: a few degrees of tilt and a pixel or two of length or place, from `rand`. Marks say hair, fringe, pleats, teeth, flame, ticks and shading. They are never used to bend an outline.
5. **Outlines are true at rest.** Straight sides are straight, corners are even, circles are round, and nothing is tilted for charm. The quirk is in the marks, the proportions and the choice of parts.
6. **Wobble belongs to motion.** While a thing moves, even in a small wiggle, its outline may be redrawn a few times a second, a hand redrawing it, and it is true again when it comes to rest. `wobble` is a value of the style, zero at rest. See "Wobble" below.
7. **A thing carries its name.** Set in capitals in IBM Plex Serif Bold, tracked wide (180), in `letter`, centered under the thing. A scene may leave names off; a sheet, a cast member standing alone and a portrait keep them.
8. **Things are framed by stitches, rings and stars.** A stitch is a dashed line in `line` (or `sun` on a dark paint) just inside an outline. A portrait sits in a stitched oval. The four-point compass star is the manner's one ornament, and only an ornament: it never stands in for what a thing shows, a screen's content or a watch's time.
9. **Proportions are folk, not exact.** Heads are large, hats are tall, a gear has fat teeth. Simplify to the two or three parts that say what the thing is, then let each be a little generous.

## The palette

| Name | Value | Used for |
|---|---|---|
| `hide` | `#d39a55` | the bare part of every thing |
| `line` | `#2a1708` | every cut and every mark, darker than the ground |
| `edge` | `#b48c5a` | the light edge beside an outline, and nothing else |
| `letter` | `#f6efe0` | names and titles |
| `cobalt` | `#4a78f0` | paint |
| `barn` | `#ec4a36` | paint |
| `sun` | `#ffd23c` | paint; buttons, plates, stars |
| `leaf` | `#3cbf6e` | paint |
| `peony` | `#f5a8c8` | paint |
| `cream` | `#fbf4e6` | paint; paper, cloth, marks and scratches on dark paint |
| `walnut` | `#a65a2c` | paint; hair, wood |
| `coal` | `#1e1914` | paint; the darkest cloth, below the ground. Lines on it are scratched in `cream` |
| `skin-gray` | `#9ca5b1` | a person's skin in gray, Default's `steel` |
| `skin-yellow` | `#f0b43a` | a person's skin in yellow, an emoji's with no skin tone, deeper than `sun` so a sun cowlick reads on a face |
| `skin` | `#f0b43a` | the skin a person takes unless a sprite says otherwise: the yellow |

## One ground

Tooled has one look, the built-in style `tooled`: a plain dark hide ground, `#594831`, hsb(34, 45, 35), with no pattern. Every thing reads as a bold, bright piece of hide lying on it: the bare hide is a lighter tan than the ground, the paints are bright against it, the cut is darker than the ground so it reads against both, and the names are set in `letter`, a cream. The light edge is a dim tan that lifts a thing off the ground without glaring; it is only ever the light edge, and a mark or a scratch on dark paint is `cream`. A drawing never paints with the ground's color by name; a bare part says `hide`. The ground casts no shadow, and type is set in IBM Plex Serif Bold.

Tooled has no twin, so there is nothing to switch to. A scene that names `tooled-night` or `carved-night`, the names of the night look it once had, is drawn in `tooled`. Tooled's palette is laid under every style's own, so a member drawn in it loads in any look; on a light ground, a style that says no `letter` or `edge` of its own takes a dark pair instead, `letter` from Tooled's `line` and `edge` from its `cream`.

## Sizes

Tooled was settled large, at about 240 px and up with the 6 px line, and large is its first register. Most Liven graphics are bold and illustrative, a few on screen at a time, so a member's large form is the one that must be excellent, and it is drawn and approved first. Small forms serve it and never set its limits.

- **A member has up to three forms.** *Full* is the large drawing; used smaller it sheds its marks, stitches and scratches, and serves down to about 96 px. *Small* is a separate drawing for about 32 to 72 px. *Mark* is a separate drawing for about 24 px. One drawing cannot shed its way to 48 px, because the proportions change there; shrinking the large drawing is never the answer, and each form is drawn in its own pixels. The three are one cast member's file: its own `[[shape]]` is the full form, at the file's `height` with `lines = "scale"`, the `height` the pixels of its own space that stand for the 240 px box every cast shares and `drawn = 240` the height a sprite with no `size` is drawn at, so a member is the size its Default and Neomod namesakes are, and `[form.small]` and `[form.mark]` each give their `height`, the height a sprite is `under` when it takes them, and their own shapes. A sprite asks for its height with `size`, and the engine picks the form and sheds what each shape's `shed_below` leaves out (`docs/liven.md`, "A cast member's sizes").
- **The line and the edge thin by size**, faster than the thing does, so a small form's line is near the proportion the large form's is: the edge a little over half the line and offset by about half of it. These are the built-in `[drawing]` values a shape with `stroke_width = "line"` and `edge = true` is drawn at:

| | Large | 96 px | 48 px | 24 px |
|---|---|---|---|---|
| Line | 6 px | 4 px | 1.5 px | 1 px |
| Light edge | 4 px at `[3, 3.5]` | 2.5 px at `[2, 2.5]` | 1 px at `[0.75, 1]` | 0.75 px at `[0.5, 0.75]` |
| Edge tone | 0.85 | 0.75 | 0.65 | 0.55 |
| Marks | rows | one short row | none | none |
| Stitches and scratches | yes | none | none | none |
| Paints | two or three | two | one or two | one, plus one bare part |
| A person's face | lids, brows, nose, smirk | dot eyes, brows, smirk | dot eyes, a flat mouth or none | dot eyes, on a bust |
| Name | 19 px | 10 px | none | none |

- **What a small form keeps.** The silhouette, one bare part, and one or two paints. It drops marks and stitches first, then inner detail, then the face. A thing is never all paint at any size.
- **A person's head grows as the figure shrinks.** At 48 px the head is a third of the height and the arms and torso are one silhouette. At mark size a person is a bust, which keeps the eyes and the hair; a full figure at 24 px is a blob.
- **A small face never smiles.** At 96 px a face has dot eyes, brow strokes and the smirk. At 48 px it has dot eyes and a flat mouth, or no mouth: the turned end is dropped, because a 5 px mouth cannot say "smirk" and reads as a smile. At 24 px it has dot eyes only.
- **The light edge matters more as a thing shrinks, and is dimmer.** It is what separates a coal thing from the dark ground at 24 px, so a small form always carries it; a thin edge drawn at full strength reads hot, so its tone, the opacity it is drawn at, falls with the size (`edge_tone` in the style's `[drawing]`).
- **A name is drawn at 96 px and above, never below.** At 96 px it is 10 px tall; 7 px is not reliably readable.

## Wobble

In the engine as the style's `[drawing] wobble` (`docs/liven.md`, "A style"), 3 in `tooled` and 0 elsewhere; `wobble = false` on a shape, a group or a sprite keeps that thing true.

- It is one value of the style, the outline's displacement in pixels, so a whole look has one hand. 3 is the value drawn.
- It is zero for a thing at rest and rises with how fast the thing is moving, turning or scaling, so a `fly`, a wiggle or any accent gets it without asking.
- It is stepped: redrawn about eight times a second and held between. Continuous noise reads as jelly.
- It applies to every outline, `rect`, `disc` and `text` included.
- A member with parts bends part by part: a turning forearm is redrawn while the body it hangs from stays true, and the whole member bends when it all moves. What a scene draws in a member's slot bends by its own motion, so a ball rolling across a laptop's screen leaves the case true.

## Likenesses

A portrait of a public figure follows the same rules and adds three.

- **The face is deadpan, with a smirk.** Skin, drawn with the 4 px line: a lid line over each dot eye, a brow stroke each with one set higher, a short hooked nose, and a mouth that runs flat and turns up at one end. No smile and no rosy cheeks. The head has a jaw and ears; it is not an oval.
- **Likeness is carried by what the person wore and grew**: hat, hair, beard, collar, coat. Lincoln is a stovepipe hat, a jaw beard without a moustache, and a bow tie. Napoleon is a bicorne with a cockade, a forelock and epaulettes. Shakespeare is a high brow, a ruff, a goatee and an earring.
- **The bust sits in a stitched oval**, coat clipped to it, with the name and the dates (italic) beneath. One thing may pass the frame, as Shakespeare's quill does.

## Building a face

A face is botched by placement more often than by drawing. These hold for every head, generic or famous.

- **The features stack in one order, top to bottom, and none overlaps the next:** hair or hat, brows, lids, eyes, nose, mouth, chin. Each has its own band of the face.
- **The eyes sit at the middle of the head's height**, not in its upper third. A bald head or a high brow is empty skin above them.
- **A brow is a short, nearly straight stroke** lying close above its lid, about one line's width of skin between them. Never an arch: an arch over a lid reads as a closed eye or a pair of spectacles.
- **The nose starts at the level of the eyes and ends well below them**, at about two thirds of the way from the eyes to the chin. A nose that ends between the eyes joins the brows into one shape.
- **The mouth sits below the nose with clear skin between**, and a moustache sits where the gap would be, never over the nose's tip.
- **Nothing else is cut into the forehead or the cheeks** unless the likeness needs it, as Lincoln's creases do. A stray arc on a forehead reads as a second mouth and turns the face upside down.
- **A hat is worn, not hung above.** Its brim crosses the forehead and hides the top of the head; hair or a forelock may show below the brim. No skin shows between hat and head.
- **Check a face at the size it is used.** Draw the still and look at it before calling it done: does it read as a face in one glance, right way up?

## People, animals and plants

From the second set of references (a chief, Lincoln in profile, Paul Bunyan, a boy, a bear, a cardinal, a pelican, flamingos, a sunflower, a peony, an ear of corn, a pine).

- **A person stands with attitude.** Wide shoulders, a narrow waist, elbows out, feet apart. The stance says more than the face does.
- **An animal rests in the pose that names it, and no two share a body.** The butterfly is seen from above with both pairs of wings spread; the snake from above in a broad S that fills its box, its head lifted and turned; the hummingbird is small in its box and hovers, wings raised, its `perch` the pose it turns to. The duck is a mallard. The horse has a longer neck and longer legs than the dog and a full mane and tail, so the two never read as one body.
- **An animal is a silhouette in profile.** One paint or bare hide for the whole body, one small accent of a second color (a beak, a comb, a mask), and a face that is emotionless, never missing: see "An animal's face" below.
- **Marks follow the form.** Feathers are barbs off a rib, fur is short ticks along the body, and a wing or a tail is rows laid the way it grows.
- **A plant is built from one part repeated.** A sunflower is one ribbed petal in two rings, corn is a grid of kernels between husk blades, a pine is rows of strokes off a painted trunk. A center is painted and then tooled: rings of struck marks round a bare boss, never scattered dots. Where petals are in two rings, the back ring is bare and the front one painted.
- **A leaf has a rib and barbs.** Grass is a tuft of three blades fanned from a point, never a lone tick.
- **A thin part is a tube.** A leg, a neck or a stem too thin for an outline is one wide cut line with a narrower line of paint down its middle, as the flamingo's neck and legs are: one shape, its `stroke` the `line` and its `core` the paint, `core_width` wide. A bare cut line would vanish on the dark ground.
- **People differ by hair, clothes and stance, not by face.** The cast's fifteen people, five pairs of a man and a woman (the `boy` and `girl`, the `dude` and `gal`, the `gent` and `lady`, the `grandpa` and `grandma`, the `neighbor-man` and `neighbor-woman`) and five drawn as neither, one at each age, with no beard, dress or skirt (the `kid` in a `leaf` hoodie, the `adult` in a `cobalt` pullover and `cream` trousers, the `relative` in a `walnut` overcoat and a `barn` scarf, the `elder` in a `barn` sweater with spectacles and a stick, the `neighbor` in `leaf` overalls and a `barn` cap), share one head and one deadpan face; a moustache, a beard, spectacles, freckles, a cowlick, pigtails, a ponytail, a bun or curls is added on top. The dude is a man in a `barn` jacket cut long, a `cream` shirt's V, a `coal` tie and slacks. Tooled's people are the identity table in `briefs/liven-rigged-cast-brief.md`, which Default and Neomod draw the same people from: each person's hair, garment, accessory and rest stance there, in these paints.
- **Skin is yellow or gray, and a sprite chooses.** No person has a flesh color, and no person's skin is bare `hide`. Every person takes its skin through its `skin` param, `skin = "skin"` in `[params]`, and paints its face, ears, neck, hands, bare legs and the core of a bare arm's tube `$skin`. The palette's `skin` is the yellow, `skin-yellow`; a sprite asks for the gray with `with = { skin = "skin-gray" }`, and a scene changes all its people at once by setting `skin` in its `[style]` overrides. The three roles are laid under every style, so a person loads in any look.
- **A member built from people draws them as their own files do, and the line parts them.** A bust, a crowd or a figure at a desk takes its person's head, hair and garment from that person's file, at a larger size where the head is the subject; the people overlap and the cut line parts them, as a near limb is parted from its body. A hand alone is one piece in its skin with the line and the light edge, its crease struck at the detail's width, its fingers on gentle curves and never a stack of tubes. A hand is caught in the middle of what it does: its measures are taken from a real hand, its thumb bends only as a thumb bends, and no two of its fingers are the same length or stand at the same angle.
- **A profile is a likeness too.** Lincoln is drawn side-on, by his brow, nose, chin beard and hat.
- **A name may run beside its thing**, down the side or along a curve, as well as under it.

## An animal's face

- **An animal is emotionless, not faceless.** Its face has at least eyes, a nose and a mouth, with ears where the animal has them, all level and deadpan. A dot eye wears a lid line, as a person's does. A bird's mouth is the line of its beak, struck from the base to the tip, and its nose a nostril, one small dot at the beak's base.
- **Where the profile has room, the face stays in profile.** A dog's long muzzle takes one eye under its lid, the nose at the tip, and a drop from the nose to a level mouth. The jaw is drawn deep enough that the mouth has hide under it; a mouth on the jaw's own line is no mouth.
- **A body in profile may carry a head turned to us** when the profile leaves no room for a face, as a cat's short muzzle does: the body side-on, the head frontal with two ears, two eyes with their slits and lids, a nose, a level mouth and whiskers. A muzzle added to a profile head reads as a second, tiny face; turning the head is the answer.
- **The face keeps down the sizes**, as "Sizes" says: eyes, nose and mouth at 96 and 48 px, two eyes alone at 24, and the turned head at every size.

## Things at work

The built-ins `laptop`, `code`, `robot` and `chip` are these, drawn from the spike's `tries/tech.liven`, which also tried an algorithm, building, tools and a process.

- **Code is rows of struck bars.** A keyword is a short bar in one paint and the rest of its line a longer bar in cream, each a little off level, on a coal screen in a bare frame. No real letters: a scene that needs words to be read sets them as `text`.
- **A screen is a painted panel in a bare case.** At rest it shows its glass by a glint, two short parallel struck lines in cream at its upper left, the second shorter, and the panel is the outline the device's `screen` slot is clipped to, so a scene's own content takes the glint's place. The compass star is an ornament, never a stand-in for a screen: on glass it reads as nothing. A watch shows the time instead, a cream dial with twelve ticks, the quarters heavier, and coal hands at 10:10 round a `sun` pin, and a tablet a home screen, a grid of small cream tiles with a few painted. A chip carries a `sun` die with a square struck in it and four short cream traces, never the star, and a thought three cobalt dots, as a chat does. Earbuds are the two buds alone, large, one upright and one leaning across it, each a cream head on a long stem with a grille slit and no round on it; their case shows only in `closed`.
- **A device is a bare case with painted parts.** A keyboard and a mouse are plates and keys; a cord is a tube with a walnut core; a pad, a bud or a strap is painted against the bare case. A device shows the feature it is named by: a mouse its wheel and its cord, a handset its two plain cups and a cord in two loose loops from the end of its handle, a server its rack ears, screws and vents, a microphone its grille and the yoke that holds it. A device's lamps are left bare, hide-colored discs on a painted part, as a server's three are on its cobalt bays: the light is the bare hide, so a lamp that blinks is the hide coming and going.
- **A window is a bare frame, and its siblings differ by their own.** A window and a browser are a bare frame with three barn buttons in its bar over a cream pane, the slot `screen`, each told apart by what only it has, never by a different filling in the same frame: a window has a centered title, a walnut sidebar with one row picked in cobalt and a grid of cobalt icons with their names struck under them; a browser has a walnut tab strip with the open tab joined to a toolbar of back and forward chevrons and an address pill with its lock, over a page of a nav strip, a picture and body lines. A terminal is dark all through, a coal frame over a coal pane, with green `$` prompts set in IBM Plex Mono, a cream command, plain output lines and a cream block cursor; it reads apart from `code` by its prompts and its plain lines with no keyword's paint. A browser's loading line, unseen at rest, is drawn in the color it lies on and flashed by a staggered `color` accent.
- **A line of text is a struck line**, `fill = false` with a round cap, in the line's color: a title at the line's width and a body line at the detail's, and cream where it lies on a painted part. **Where the word is the widget, it is a word**: a button's label, `OK`, and a field's typed text, `Hello`, are real `text` in the style's face, as a terminal's `$` and a badge's count are; prose, lists and output stay struck lines. A field, a banner and a menu are cream pieces with the light edge; a field sits in a cobalt focus ring with its caret a struck bar after the word; a button is a cobalt cap standing on a walnut side, which `press` sinks it onto; a switch is a toggle, a bare housing round a coal channel with a cream knob on a walnut side, a ring on the dark half when off and a bar on the half lit `leaf` when `on`; a fill, a pick and an app's tile are cobalt. A banner comes from an app: a cobalt tile with a bell and the barn badge, a heavy title over a lighter line, and a time stub at its top right. A progress bar is a barber pole, broad cream stripes on its cobalt fill, resting three fifths full. A menu is a title lit cobalt in its bar dropping a cream panel, with walnut shortcut stubs at the right, a separator, a check and a submenu's chevron. An app's stand-in glyph is three plain cream solids, a circle, a triangle and a square, that name no app, with a barn badge and its count half off the tile's corner.
- **A pointer and a pointing hand are silhouettes with the light edge.** The pointer is cream, its slant and its tail in its outline, so it reads apart from `arrow`; the hand is the people's mitten from the back in its `$skin`, its first finger up and the curled fingers parted by struck lines, with no cuff.
- **A machine is plates and bolts.** Its parts are rounded rectangles and discs, with pins, keys, rollers and grilles struck as rows of marks. A robot may wear the deadpan face; a laptop, a chip and a press have none.
- **An abstraction is drawn as a thing.** An algorithm is a tree of discs with the path found through it laid as a painted tube; a process is a belt carrying one piece through its three states.
- **A tool is its silhouette**, bare or painted, with a stitch or a few scratches for grip, crossed over another when there are two.

## Glyphs and emoji

From the built-ins `arrow`, `check`, `cross`, `heart` and `face`, which are the examples a new sign or emoji is made from.

- **A sign is one silhouette with the light edge.** An arrow is its bare shape, marks struck along the shaft, pointing right and tilted by the scene that uses it. A check and a cross are tubes, a cut line with paint down its middle, leaf for yes and barn for no, set in a bare ring, which is the frame a sign stands in.
- **An emoji is a thing, not a glyph.** A heart is a painted heart with a bare highlight and marks down one lobe. A face is the deadpan face on a sun disc, with bare eyes under their lids, one brow up and the mouth turned at one end. Nothing in Tooled grins, winks or weeps: a feeling is said by the brows, the lids and the mouth's one turned end.
- **Each takes its paint through `paint`**, so a scene writes `with = { paint = "cobalt" }` rather than a new cast member. A new sign is made the same way: one silhouette, one bare part, one paint, a ring where it is a sign, and its small and mark forms drawn in their own pixels.

## Rigging

A member that moves is rigged in its file: its parts, `[group.<name>]` each with the `joint` it turns about, its poses, its gestures and its slots (`docs/liven.md`, "Rigging a member"). A rigged member is drawn to these rules:

1. **Each part that moves is its own shape or group**, never one path with another. An arm that waves is not a subpath of the shirt.
2. **A limb is a tube with round caps, or a part that overlaps its neighbor at a round joint**, so a turn opens no gap. The overlap is a rule of draw order as much as of shape: a sleeve starts under the shirt and a leg under the shorts, and a forearm's round end lies over its sleeve's at the elbow.
3. **A face's brows, lids and mouth are single paths**, each with an `id`, so a pose morphs them by `d`.
4. **A part seen hinged from the front is drawn foreshortened.** A lid or a flap that folds toward us is drawn with few lines running across the fold, so a two-number `scale` squashes it cleanly, or its outline is morphed by `d`. An eye's lid is a part of its own clipped to the white, which `closed` brings down by its group's `at`, with a lash line across its edge so a shut eye reads as an eye.
5. **The light edge is drawn per part**, before the part's first shape, so each part that carries one is drawn on what lies behind it, never flush with it: a raised forearm's edge lands on the shirt, which parts the two.
6. **The full form is rigged; the small and mark forms rest.** A sprite drawn small keeps its parts' names, so a scene's gos and plays still name them, and moves nothing.
7. **A limb bends wherever a real one does.** A person's arm is an upper arm at the shoulder, a forearm at the elbow and a hand at the wrist; its leg is a thigh at the hip, a shin at the knee and a foot at the ankle, the shoe the foot's. An animal's leg is a thigh at the hip and a shin at the joint mid-leg, which holds the paw or the toes. A member is never given a limb in one stiff piece.
8. **`walk` is one stride.** A leg sweeps back planted at an even pace, its shin turned back against it so the foot stays level, and comes forward with its knee bent, the other leg half a stride behind, while the body sinks a little as the legs spread so the planted foot stays on the ground. A person steps toward the right and an animal the way it faces; an arm that rests on a hip or holds a thing does not swing. A gait that carries the member along states its `stride`, the px one play carries it drawn at 240 (its own px × 240 ÷ its `height`), worked out from the leg that makes it, so a scene carries the sprite that far each `span` and the planted foot does not slide.
9. **A bird flies by its two wings**, each a part that turns at the shoulder. The far wing is drawn behind the body in a leather the near wing is not (`coal` behind `walnut`, `walnut` behind `coal`), hidden by the body at rest; in the air the near wing's own light edge, drawn per part, lands on the far wing and parts the two. A wing's folded and spread outlines are written along the one line out from the shoulder, so the morph between them in `flight` never twists, and its struck feathers turn with it as written. `flight` lays the body as the bird flies (level, tipped up to hover, stretched out), `fly` is one beat a scene plays with a count, and `take-off` and `land` are played as a go starts. Where a raised wing would cross the head, `flight` moves its shoulder back onto the back by `at`; where turning cannot carry a part where flight needs it, as a flamingo's neck drawn out level, the pose morphs its tube by `d` and moves the head to its end by `at`. A beak is two halves, the lower the part `mouth`, hinged at the gape, so `sing` opens it; the cut between the halves is the beak's line.
10. **An animal moves by its own gait**, every limb taking part, and a gait is judged as a strip of frames rather than as a file. Four legs step in their real order: the horse's walk four beats a quarter apart, the turtle's crawl in diagonal pairs, the far legs `walnut` behind the near, cut in a thinner line (`stroke_width = 5`) with no light edge, so they recede. Where a foot is down for more or less than half the stride, as in a gallop, its leg's tilt is a triangle written as `swing` accents whose sizes are its harmonics; where the gait is uneven by nature, a hop or a leap, `body` takes a horizontal `by` against the even carry, so the feet stand still while they are down. A swim runs a wave down the body to the tail with the fins working, and a slither runs humps down a body of rounds, each round a part of its own (`segment-1` behind the head), its `stride` the speed the humps travel back so each stands still on the ground. A body of many rounds is cut twice: first every round in `line`, grown by the line's width, then every round's paint over them all, so the cut shows only round the whole tube. A cut round each round reads as a millipede's legs, and a light edge per round smears along the body, so the rounds carry none. A butterfly's wings beat by a two-number `scale` through edge-on; a rest cannot be restated by a pose, so its far wings are drawn already leaning back from the near, and its feelers are fine lines with a knob.
11. **A thing on a screen moves by what it does.** A fill that grows along a track is posed by its own `size` and `at`, never a scale, so its round end stays round, and its `empty` pose puts the part out too, so no sliver is left. A line that lengthens as it is typed is jointed at its left end and grown in overlapping steps of a two-number `scale`, which keeps a struck line's width, the cursor riding its end. A pointer and a pointing hand are jointed at the point that clicks, so `click` dips them there. A gesture only goes out and back, so a step that should stay, as a menu's pick moved to another row, is a pose; `choose` steps the pick down a row and back with a flash, and `launch` hops an app tile twice. `press` sinks a button onto its light edge.

## What Tooled does not do

- No gradients, glows, drop shadows, blurs or highlights.
- No all-paint things and no outline-only things.
- No SF Symbols standing in for a drawing.
- No put-on cheer. A thing that is not a creature has no face, so no smiling sun. A person may smirk and never grins. Attitude comes from the stance, as hands on hips do, and warmth from the color, the marks and the proportions.
- No bent or tilted outlines in a still.
- No faces that try to be a likeness by their features.

## Known gaps in the engine

None is known. A gap found later is listed here. Tooled, like any style folder, asks only for what a style file, a cast member and the engine's drawing keys can say; a way of drawing the engine lacks needs adding to the engine before a manner can use it.

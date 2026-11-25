# Neomod: the spike's notes

A first draft of the `neomod` look, drawn to be looked at, changed and approved. These notes give the reading of the mood board, what each sheet tries, the rules as the drawings now stand, what the drawings suggest for the brief's three open questions, what the look does not do, and what the engine could not draw. They are the material the rules are approved from, not the rules: `docs/neomod.md` and the shipped style folder are written after approval.

The first round was reviewed on 2026-11-25, and the second round redraws it to the user's answers (`briefs/liven-neomod-manner-brief.md`, [B11] to [B13]):

- **The treatment** sits between panel (A) and panel and sign (C), about 60 to C and 40 to A. The first round was drawn in C; the second keeps C's tilted bodies, lit parts and sign shapes and gives A's hardware more weight: a lamp sits in a bezel or on a clip, and the halos are smaller. A third pass, at the user's word, cut what the second had added for its own sake: the screws and rivets, the clock's row of bulbs and its enamel hour arc, and the gear's separate pilot lamp.
- **The person is drawn twice**: a plain figure, a console operator with a lit badge, and the robot, now a member of its own.
- **Three drawings changed.** The gear's red lamp in a black hub read as a famous film's computer; its center is now a green lamp, lit, on a navy hub. The chat's spark is gone, and the clock's starburst, the sheet's one, is now the clock's lit part, standing on its plate's dark corner in place of the row of bulbs. The lock's glow is cut to about half its reach. The document is a sheet clipped to a board, and the folder's front is cut on a bolder tilt; both lean as a sign's board does.

The first round's pictures are kept beside the second's in `out/` as `neomod-r1.png`, `neomod-sizes-r1.png`, `neomod-beside-r1.png` and `neomod-motion-r1.png`, untracked as every picture is; the first round's files are in the repository's history.

## The mood board

Eleven images, kept out of the repository since they are other people's work, and described here instead. The user's words for the look: "a retro-modern-mid-20th-century-futuristic-tech look."

The board has two strands and one outlier.

**Consoles and instrument panels of the 1950s and 1960s, seven photographs.** A rack of tape reels, switch rows and a small screen in blue-gray panels with putty plates screwed onto them. A desk calculator's field of round keycaps, half cream and half gray, under a hood with a row of amber number tubes. A plate of binding posts in rows, orange, violet and cream. A round gauge in a heavy black bezel, its cream face ruled in black with an orange outer scale and two red needles. A bank of narrow modules, each a blue strip on a putty slab with a navy knob above and below. Rows of toggle switches with glossy caps in orange, black and red, throwing long shadows. Three cream pointer knobs on a gray plate over two rows of lit square buttons, green, yellow, red and navy.

**Roadside signs of the same years, three pictures.** Two photographs of motel signs at dusk and one sheet of flat drawings of nine signs.

**A robot, one picture.** A robot in a coverall and a cap, amber eyes lit, standing in the rain under orange and teal neon. It says the tech is to have character, and that light is seen against dark.

What the board shows, by the list the brief asks for:

**Shapes.** On the panels: rectangles with small corner radii, standing in rows and grids; circles everywhere (keycaps, knobs, bezels, jacks, reels, screw heads); a thing is a plate with parts fixed onto it, each part a simple solid. On the signs: a board that is never square, a kite, a tilted trapezoid, a boomerang, an arrow, often two or three boards overlapping; starbursts of four and eight points, some on stalks fanning from the top; a ring or a row of round bulbs along an edge; a disc for each letter.

**Palette.** Sampled from the photographs where a patch read true, and set by eye for the tubes, which a camera burns out.

| What | Hex | From |
|---|---|---|
| panel enamel, slate blue-gray | `#5f7e82`, `#787e82` | the rack, the calculator |
| a hood, dark navy | `#283846` | the calculator's hood |
| keycap and face cream | `#f7ecd7`, `#fef7e1` | the calculator's keys |
| keycap gray | `#85847e` | the calculator's keys |
| black cap and bezel | `#191714` | the toggles |
| toggle orange | `#fda02b` | the toggles |
| toggle red | `#e4070f` | the toggles |
| lit button green | `#357f50` | the button rows |
| bulb amber | `#f2b332`, `#f2cc78` | a sign's bulbs, the robot's eyes |
| dusk sky, lavender to pink | `#8a9ed7`, `#bf9bb7` | the first motel sign |
| a sign's board, maroon | `#4b1a38` | the first motel sign |
| a sign's board, deep blue | `#003c65` | the second motel sign |
| the drawn signs' ground, slate teal | `#385a66` | the sheet of signs |
| neon orange | `#d44c18` | the robot's street |
| neon teal | `#4fbdad` | the robot's street |

The panels are quiet and cool, blue-gray, putty and cream, with a little saturated color in small pieces: a cap, a needle, a lit button. The signs are the reverse, dark boards and a dusk sky with color as light: pink, turquoise, red, amber.

**Line or no line.** No drawn outline in either strand. On the panels a part is told from the plate by its own color and by the shadow it throws. On the signs the only line is a tube of light, and the flat drawings of signs use none at all.

**Texture and light.** The panels are enamel and molded plastic, smooth, lit hard from one side, so every knob and cap casts one dark shadow with a clean edge. The signs' light is of three kinds: a tube, a bright nearly white core in a color with a soft halo round it; a bulb, a small disc with a hot center, in rows; and a lit face, a flat panel of color brighter than what is round it. No grain, no print effects, no overprint.

**Type.** On the panels, small engraved capitals in a plain sans, white on the enamel, widely spaced, under or beside the part they name. On the signs, a script over block capitals, and letters each on its own disc or tile; the block capitals are a plain condensed sans. No sign's own lettering is drawn here ([B02]).

**How things are simplified.** A panel is already a simplification: every control is a circle or a rounded bar on a flat plate. The drawn signs flatten a sign to a board, a second color, and dots for bulbs. The robot is a helmet, two lamps for eyes and a number plate: a face made of hardware.

## The sheets

Each is drawn from `spikes/drawing-manner/` with the `liven` this checkout builds, into `spikes/drawing-manner/out/`. There is one look, `styles/neomod.toml`, and so one picture of each sheet.

| Sheet | Pictures | What it tries |
|---|---|---|
| `tries.liven` | `neomod-tries.png` | A clock (as a gauge) and a rocket drawn three ways, to choose a direction from. |
| `sheet.liven` | `neomod.png` | The nine things (document, folder, chat, clock, lock, gear, person, robot, rocket) at 240 px, a name under each. Each is its prop in `props/`, so the sheet and the size study show one drawing; every part that could move is its own shape with a pivot where it turns. |
| `sizes.liven` | `neomod-sizes.png` | The nine things as props (`props/`), each with a full form, a small form and a mark, used at 96, 48 and 24 px. |
| `motion.liven` | `neomod-motion.png` (a strip, `--strip 0,4,8`), `neomod-motion.mov` | Six of the things moving by their own parts for four seconds: the clock, lock, gear, robot, rocket and chat. The gear and chat are redrawn as in the second round; the rest are the first round's, drawn in the scene. |
| `beside.liven` | `neomod-beside.png` | This folder's props next to built-in members drawn in the Tooled manner, as a `neomod` scene gets them from the fallback chain: the kid and the baker beside the person. |

`out/default.png` and `out/tooled.png` are the same eight things drawn from their own spikes, for comparison.

### The three tries

- **A, panel.** Hardware alone. The clock is the board's gauge on a putty plate screwed down at its corners: a black bezel, a cream face, an orange scale, a black and a red needle, a brass hub. The rocket is built as a console's parts are: a cream hull, an orange cap for a nose, black fins, a jack for a porthole. Every solid part casts the one hard shadow.
- **B, sign.** Sign shapes and tubes alone. Each thing is a board in a sign's shape with the thing drawn on it in tubes: the dial turquoise, the hands pink, bulbs round the board, a starburst on a stalk; the rocket climbing across its board with two sparks.
- **C, panel and sign.** The hardware of A in the shapes of B, with one thing lit. The clock's plate is cut as a sign's board in navy enamel, with a starburst behind its corner and a row of bulbs along its top. The rocket has a sign's swept fins, its porthole is a lit lamp and its flame is a tube.

**The treatment chosen: C.** Every other sheet is drawn in it; A and B stay on the tries sheet, and the user may point at either.

- A is true to the panels but has no light and no sign in it, so it is half the board, and without the shadow it is a plain flat drawing.
- B is the most striking picture, and the weakest manner. A tube shows only against dark, so every thing needs a board under it, and a board under every thing is a tile, which makes the eight things one shape. A thing drawn in outline alone has no parts to tell apart by color. A halo is two or three wide strokes, which will not survive 48 or 24 px.
- C keeps what makes a thing readable at any size, solid parts in a few enamels, and takes from the signs what is cheapest to carry: the silhouette (a board that is never square, a swept fin, a starburst) and one lit part to a thing.

## The draft rules

**Register.** Optimistic period hardware: the control panel of a 1950s console in the shapes of a roadside sign, with one part of each thing lit. Solid, enameled, a little showy. Seen beside `tooled.png` and `default.png` it is plainly a third manner: Tooled is a line on the ground, `default` is flat pieces parted by gaps, and `neomod` is solid parts with weight and a light.

**Shapes.** A thing is a few solid parts fixed onto a body.

- **A body is cut on a tilt.** The main part of a thing, a sheet, a folder's front, a bubble, a plate, a lock's body, has a top edge that falls or rises a few degrees and sides that lean, as a sign's board does, with corners rounded 10 to 16 px at 240. Nothing that could be a rectangle is one. Round things stay round.
- **A starburst, lit, on a corner.** One at most on a sheet, the clock's, standing on its plate's dark corner as the clock's one lit part. The first round's two enamel ones read as the look's tic.
- **Hardware only where it does something.** A lamp sits in a black bezel or on a clip, and a dial has its bezel: the panel's share of the treatment. No screw, rivet or row of bulbs is added for its own sake; the user cut them on seeing the second round, and the things read cleaner for it.
- **Two figures.** The person is a console operator of the period: a maroon jacket cut wide at the shoulder, a cream shirt's V and a black tie, navy slacks, hair in one swept piece, skin in one warm tone, and no drawn face. The robot is a cream helmet with two lamps for eyes in a navy visor, a coverall with a number plate, steel arms, and no skin.

**Line.** None. A part is told from the part under it by its own color and by the hard shadow it casts. The only line is a tube of light.

**Palette, by role.** A few enamels for bodies, and color in small parts.

| Role | Hex | Use |
|---|---|---|
| `cream` | `#f7ecd7` | the light enamel: a sheet, a dial's face, a hull, a helmet |
| `plate` | `#d9d2bd` | putty: a faceplate, a folder's front, a gear |
| `steel` | `#8d8e88` | bare metal: a shackle, an arm, a screw head |
| `hood` | `#283846` | dark navy: a board, a nameplate, fins, whatever a lamp sits on |
| `black` | `#1d1b18` | a bezel, a hub, a hand |
| `brass` | `#c9a24a` | a hub, a terminal |
| `maroon`, `blue` | `#4b1a38`, `#1f5f9c` | a second board color, for a thing whose body is a sign |
| `orange`, `red` | `#f89a2b`, `#e2262c` | caps: a nose, a last line, a needle, an antenna's tip, a starburst |
| `amber`, `green`, `pink`, `turquoise` | `#f2b332`, `#3a8a58`, `#ff5d86`, `#3fd0c2` | light: a lamp, a lit button, a tube; a lamp's gradient writes its color as hex, so the folder's button is `green` by value, not by role |
| `letter` | `#f4efe2` | names and titles, engraved white |
| `skin` | `#d99a6c` | a person's skin, one warm tone |
| `panel`, `yellow`, `navy` | | in the palette, not used by the sheets in treatment C: `yellow` and `navy` are on the tries sheet only, as `turquoise` is, and `panel` is the ground's own color |
| `white`, `gray`, `ink` | | the shared roles every scene names, mapped onto `cream`, `steel` and `black` |

**Ground.** One look and one ground: plain slate blue enamel (`#5f7b86`), the panel itself. A style needs one variant only, and a dusk ground drawn early in the spike was dropped at the user's word. **A ground is one flat color, never a gradient**, also the user's rule. The look casts one hard shadow, straight down 6 px at 240 with no blur, at alpha 0.28. The ground is a middle tone, so a lamp does not show as light against it: that is why a lit part always sits on a dark part of its own thing.

**Light.** One part of a thing is lit, and it is the thing's signal, the part that says what it is for or that it is on: the document's lamp on its clip, the folder's green button, the chat's three bulbs, the clock's starburst, the lock's keyhole, the gear's green center, the person's badge, the robot's eyes, the rocket's porthole and flame.

- **A light reads only against something darker than it.** The clock's hour gone by was first a lit tube on the cream face and was a peach smear; it is now flat enamel. Where a body is light, its lamp stands on a small navy plate.
- **A tube** is one stroke with a `core`: the color, and a narrower near-white line down it. Its halo is the same outline drawn again under it, wider and nearly clear (`#rrggbbaa`), once or twice.
- **A lamp** is a disc of a radial gradient, a hot near-white center in its color, and its halo a larger disc of a radial gradient that ends clear.
- **A lit shape** is any outline painted with a lamp's radial gradient, as the clock's starburst is, over a halo disc.
- **A row of bulbs**, which no drawing now uses, is a line dashed into dots (`dash = [0.1, gap]` with round caps), with a `core` for each bulb's hot center and a wider dotted line under it for the halo.
- **A lamp that is out is still there**: its glass drawn dark (`#6e5220` for amber) where the lit lamp was.

**Faces.** Titles in IBM Plex Sans Condensed Bold, the style's face, for the signs' block capitals. Names under things in IBM Plex Sans Medium capitals tracked 240, small and white: the panels' engraved labels.

**Forms by size.** Every form is drawn in the full form's 240 units, so a form is a redrawing and not a scaling.

- **Full**, 96 px and up: every part, every lamp with its halo, the cast shadows, the name under it. Below 160 px the fussiest parts are shed: the robot's hands, the engraving on its number plate.
- **Small**, under 80 (drawn at 48): the body, one or two parts and the lit part, larger. No halo, no cast shadow. The document keeps its clip and lamp and two lines; the gear's green center grows; the person loses the tie and hands and the badge grows; the clock loses its hours and keeps two heavier hands and a larger starburst; the lock's keyhole grows; the robot loses its antenna and plate; the rocket's flame is one heavier tube.
- **Mark**, under 32 (drawn at 24): the body's silhouette and the lit part as large as it goes. The document is a cream board, the clip with its lamp and one orange line; the folder its two parts and a green lamp on a navy round; the chat a bubble and three bulbs; the clock a plate, a face, two hands as one stroke and the starburst; the lock a body and a round lamp; the gear a wheel, a navy hub and a green lamp; the person a head and hair over the jacket and its badge; the robot a helmet with two eyes over a coverall; the rocket fins, hull, nose, a lamp and a lit drop for a flame.

The rule the forms suggest: **the lit part is held in pixels, never under about 4 px across, and the smaller the thing, the fewer its parts.** The tilt of a body survives to 24 px and is worth keeping: it is what still says `neomod` when nothing else is left. A halo does not survive below 96 px, and a hard shadow does not either, where it reads as a smudge under the thing. The shadow wants to shrink with the thing: 6 px at 240, 2.5 at 96, none below.

**Label.** The name under a thing at 96 px and up, in capitals tracked 240, in `letter`. The look's `[label]` says so. Its face should be Plex Sans Medium and it should cast no shadow, neither of which a `[label]` can say, so the sheets draw their names as their own text (see the gaps).

**Wobble.** 0. One frame of the motion study was drawn with Tooled's value (3.0) to see: the plate's straight cuts, the helmet and the gear's teeth all bend, and the things read as soft clay, not as enamel and steel. Hardware stays true while it moves. The manner has no line, so `wobble` is the only key its `[drawing]` sets.

**Rigging and motion.** A thing's moving parts are separate shapes or groups, each pivoting where it would turn: the clock's needles at the hub, the shackle at its foot, an arm at the shoulder, the flame at the engine's bell, the folder's front at its hinge, the gear's wheel and hub about the center. In `motion.liven` six things move by those parts and nothing else:

- **A part turns about its own pivot**: the needles, the gear as one wheel, the robot's waving arm.
- **A part slides along its own line**: the lock's shackle lifts out of the body and drops back.
- **A part swells from where it leaves the body**: the rocket's flame flickers by its scale.
- **A light comes on and goes out.** This is the motion the look has that `default` and Tooled do not. The clock's starburst comes on and breathes, the gear's green center glows as it turns, the chat's three one after another as someone typing, the lock's keyhole goes dark while the shackle is up, and the robot blinks. What gives a moving thing life here is its light, not a bent outline.

The hard shadow follows each moving part, since a part is its own shape: the raised arm and the lifted shackle cast their own.

## The brief's open questions

**Are the period's print effects within the engine's reach?** The question does not arise. This board has no overprint, no paint off its line and no paper grain: its two strands are photographs of enameled hardware and of lit signs. What the board leans on in their place is light, and the engine reaches most of it with a stroke's `core`, clear colors and radial gradients. What it does not reach, a true glow and a raking shadow, is in the gaps below, and neither stopped a sheet. `neomod` does not have to wait for engine work.

**How do its roles load in other looks?** They do not, the same gap `default` has. `hood`, `plate`, `cream`, `maroon` and the rest are this palette's own, so `props/` here checks only with `--style` naming a `neomod` look. The spike adds nothing to the decision, roles laid under every style or a prop that names its look, which belongs to the arc that fills in `default`'s folder. One thing it does add: a `neomod` prop's halos are hex with an alpha, not roles, so a halo would not follow whatever palette the roles came from.

**Does the fallback cast look wrong enough to matter?** Yes, for anything a scene shows at size. `beside.liven` puts the two side by side, and the fallback members are another manner entirely: warm tan leather with a brown outline, a light edge, stitching and drawn faces, next to cool enamels with no line and a lamp. In the first round the two robots, the fallback's and this folder's, made the point in one glance, and the baker and the cat are further still. They share only the hard shadow, which the style gives to both. The members that are closest to glyphs jar least: at 96 px the heart and the chip pass as stickers on the panel, and at mark size the difference would matter little. What the drawings suggest: a `neomod` scene can borrow a glyph from the fallback chain, but a thing or a figure shown at 96 px or more wants a `neomod` drawing. **The user decided on 2026-11-25:** `neomod` is not offered until it has a small cast of its own ([B08]). In the second round the fallback robot is off the sheet, since `props/robot.toml` now stands in for it, and the kid stands beside the person and the baker: the two people of the fallback cast against this one make the same point.

## What neomod does not do

- **No outline and no light edge.** Nothing is drawn in line but a tube of light.
- **No wobble, no stitching, nothing made by hand.** Every edge is true.
- **No gradient ground.** A ground is one flat color. Gradients are for a lamp and its halo only.
- **No print effects.** No grain, no overprint, no color off its register.
- **No lettering from a sign.** No script, no letters on discs; names are engraved capitals.
- **No drawn face.** A robot's face is hardware, lamps in a visor; a person's face is left plain.
- **No light on a light part.** A lamp or a tube sits on something dark, or it is not lit.
- **No more than one lit part to a thing** (the rocket's porthole and flame are the one exception, as a flame is its own signal), and no more than one starburst to a sheet.
- **No rectangle where a tilt will do**, and no tile under every thing: a thing has its own silhouette.
- **No cast of its own yet.** The nine things here are the spike's; everything else comes from the fallback chain until the small cast of [B08] is drawn.

## Gaps in the engine

Each is something the spike wanted and the engine could not give. Each is listed, not worked round.

- **No glow.** Nothing blurs a shape or a line. A halo is stacked clear strokes, which shows as steps at 240 px (the dial of try B) and costs two or three shapes a tube. A radial gradient is a smooth halo only for a disc.
- **A shadow falls straight down.** `[shadow]` has `dy`, `blur` and `alpha` and no `dx`, so the board's raking shadows, thrown down and to one side, are drawn falling straight down. It is also one black for every part and ground.
- **A halo is a color written out.** A clear color is `#rrggbbaa` and cannot be a palette role, so every halo names its tube's color again as hex, and would not follow a change to the palette.
- **The cast shadow does not follow a thing's size.** `[shadow] dy` is one offset in frame pixels, so a prop drawn at 96 px casts the 6 px shadow of a 240 px thing, two and a half times too deep, and a small form has to turn its shadows off shape by shape. `sizes.liven` sets the shadow to 2.5 px for the whole sheet to show what 96 px wants, and `beside.liven` to 5 px for its 200 px things. The `[drawing]` table, which gives a line its width by size, has no row for a shadow.
- **A prop's name casts the style's shadow.** `label = true` draws the name as a shape that takes the style's shadow, so in a look with a hard shadow every name is doubled. A `[label]` has no `shadow` key. The sheets draw their names as their own text.
- **A prop's name is set in the style's one face.** The same gap `default` met: `[label]` sets case, tracking and color, not a face, so the engraved Plex Sans Medium cannot be a prop's own label while titles are Condensed Bold.
- **A prop has no groups.** In a scene a moving part made of several shapes is a group that turns at its origin (an arm and its hand, a flame's tubes and their light, a folder's front and its label). A prop's shapes are flat: each part that turns is one shape with a `pivot`, so in `props/` the robot's hands, the folder's label and the flame's halo do not belong to the part they would move with.
- **A light has no off.** A lamp going out is a dark glass drawn under the lit lamp, and the lamp, its halo and anything else it lights each carry the same `opacity` formula (three shapes for the lock's keyhole, four for the robot's eyes). In a scene a group could carry the formula once; in a prop, which has no groups, it cannot. A row of bulbs dashed from one line comes on only in order along the line, by `draw`; one bulb of the row cannot be lit alone.
- **A prop in this manner loads only in a look that has its roles.** As `default`'s spike found for its own: `liven check props/clock.toml` passes only with `--style` naming a `neomod` look.
- **A scene's own prop hides the built-in of its name.** `props/clock.toml` here stands in for the fallback `clock`, which is what a cast is for, but it means `beside.liven` cannot draw the two clocks side by side: the fallback members on that sheet are ones this folder has no prop for.

# Neomod: Liven's mid-century manner

Neomod is a riff on the hardware of the 1950s and 1960s: the control panel of a console, enameled and screwed down, in the shapes of a roadside sign, with one part of each thing lit. It is optimistic, solid and a little showy. Beside the other two manners it is plainly a third: Tooled is a line on the ground, Default is flat pieces parted by gaps, and Neomod is solid parts with weight and a light. It is a mood, never a copy: it takes the period's register and no sign's lettering, no designer's or studio's drawings, characters or marks, and nothing that reads as a film's or a studio's own.

Neomod is in the product as the style folder `neomod/` the engine carries (`docs/liven.md`, "Style folders"): its one look `neomod`, this text as its `manner.md`, its `manner.toml`, its `starter.toml`, the plate New Cast Member… writes in a scene in it, and in its `props/` a cast of its own of 160 members, each with its full, small and mark forms: all 160 of the built-in cast's names and none besides, the things `document`, `folder`, `clock`, `lock`, `file-stack`, `clipboard`, `photo`, `notebook`, `book`, `archive`, `trash`, `rocket`, `robot`, `arrow`, `check`, `cross`, `heart`, `face`, `chip`, `code` and `laptop`, the tech `table`, `database` and `cloud`, the things of making `braces`, `branch`, `bug`, `wrench`, `hammer`, `gear`, `crate`, `key` and `puzzle`, the signs of ideas `bulb`, `sparkle`, `brain`, `wand`, `eye`, `target` and `magnifier`, the signs `plus`, `question`, `warning`, `star`, `flag`, `pin`, `link` and `shield`, the things of time and money `calendar`, `hourglass`, `stopwatch`, `coin`, `card` and `cart`, the charts `bar-chart` and `line-chart`, the media and everyday `play`, `music-note`, `clapperboard`, `sun`, `moon`, `bolt`, `flame` and `coffee`, the places `globe`, `house` and `building`, the things of a conversation, `chat`, `thought`, `thread`, `envelope`, `bell`, `megaphone`, `microphone`, `handset` and `paper-plane`, the devices `phone`, `tablet`, `desktop`, `display`, `keyboard`, `mouse`, `watch`, `earbuds`, `headphones`, `speaker` and `server`, the hardware `camera`, `webcam`, `printer`, `router`, `plug`, `memory-stick`, `battery`, `controller` and `goggles`, the interface `window`, `browser`, `terminal`, `notification`, `text-field`, `button`, `switch`, `progress`, `menu`, `app-tile`, `cursor` and `pointing-hand`, the people in five pairs of a man and a woman, `boy` and `girl`, `dude` and `gal`, `gent` and `lady`, `grandpa` and `grandma`, `neighbor-man` and `neighbor-woman`, and five drawn as neither, `kid`, `adult`, `relative`, `elder` and `neighbor`, and the animals `dog`, `cat`, `rooster`, `flamingo`, `crow`, `owl`, `hummingbird`, `duck`, `clownfish`, `wallaby`, `rabbit`, `horse`, `frog`, `turtle`, `snake` and `butterfly`, and the plants `sunflower`, `tree`, `pine`, `palm`, `bush`, `cactus`, `seaweed`, `flower`, `tulip`, `rose`, `grass`, `fern`, `leaf`, `sprout`, `potted-plant` and `mushroom`, rigged as the built-in cast is (`docs/liven.md`, "The built-in cast's rigs"). A scene in `neomod` draws these for those names, so nothing of the built-in cast is drawn from the fallback chain's members, which are Default's and Tooled's; a new member is drawn in this manner from the rules here, and the assistant is sent this text for a scene in `neomod`. The drawings the manner was settled on are kept as reference in `spikes/drawing-manner/neomod/`: `sheet.liven` (the nine things at 240 px), `sizes.liven` (each in its three forms), `motion.liven` (six things moving by their own parts), `tries.liven`, `beside.liven` and their cast members. Nothing in Liven reads from the spike; the rules are all here.

## The rules

1. **A thing is a few solid parts fixed onto a body.** Each part is a simple solid in its own enamel: a plate, a disc, a rounded bar, a cap. Simplify to the parts that say what the thing is.
2. **A body is cut on a tilt.** The main part of a thing, a sheet, a folder's front, a bubble, a plate, a lock's body, has a top edge that falls or rises a few degrees and sides that lean, as a sign's board does, with its corners rounded 10 to 16 px at 240. Nothing that could be a rectangle is one. Round things stay round.
3. **No line.** A part is told from the part under it by its own color and by the hard shadow it casts. The only line in the manner is a tube of light.
4. **One part of a thing is lit.** It is the thing's signal, the part that says what it is for or that it is on: a document's lamp on its clip, a folder's green button, a chat's three bulbs, a clock's starburst, a lock's keyhole, a gear's green center, a person's badge, a robot's eyes, a rocket's porthole and flame, the tube of a check, a cross or a heart, an arrow's bulbs, a face's eyes, a chip's lamp, and the lines on a console's or a laptop's screen. A flame is the one second light allowed, since a flame is its own signal.
5. **A light reads only against something darker than it.** A lamp or a tube sits on a dark part of its own thing, a navy plate, a black bezel or a clip. Where a body is light, its lamp stands on a small `hood` plate of its own. A light on a light part is not lit; it is drawn as flat enamel instead.
6. **Hardware only where it does something.** A lamp sits in a black bezel or on a clip, and a dial has its bezel: that is the panel's share of a thing. No screw, rivet or row of bulbs is added as texture, and a halo stays close to its lamp; a screw that is what a thing is named by, as a rack's ears are screwed into it, is no texture. Nothing is drawn for its own sake.
7. **A starburst, lit, at most one to a sheet.** Where one is drawn it is part of the thing's shape and is its lit part, as the clock's stands on its plate's dark corner; it is never an ornament added beside a thing.
8. **True moving and at rest.** The style's wobble is 0. Enamel and steel stay true while they move; a bent outline would read as soft clay.
9. **A moving part is a shape of its own.** Anything that moves is its own shape with its pivot where it turns, with an `id` that names it (see "Rigging").

## The palette

A few enamels for bodies, and color in small parts.

| Name | Value | Used for |
|---|---|---|
| `panel` | `#5f7b86` | the slate blue enamel of the ground; a drawing never paints with it |
| `cream` | `#f7ecd7` | the light enamel: a sheet, a dial's face, a hull, a helmet |
| `plate` | `#d9d2bd` | putty: a faceplate, a board, a folder's front, a gear |
| `steel` | `#8d8e88` | bare metal: a shackle, an arm |
| `hood` | `#283846` | dark navy: a board, a nameplate, fins, whatever a lamp sits on |
| `black` | `#1d1b18` | a bezel, a hub, a hand, a clip |
| `brass` | `#c9a24a` | a hub, a terminal |
| `maroon` | `#4b1a38` | a second board color, for a thing whose body is a sign; the dude's jacket |
| `bakelite` | `#7a4a2c` | the one brown enamel, a radio's bakelite: a vest, an overcoat, brown hair, brown trousers and skirts, a cane, the horse, the mallard's breast |
| `rose` | `#e9a0ae` | a soft pink enamel, a body color for a person's garment; `pink` stays a light |
| `blue` | `#1f5f9c` | a second board color, for a thing whose body is a sign |
| `navy` | `#2b3f63` | a second dark navy |
| `orange` | `#f89a2b` | a cap: a nose, a last line, a needle |
| `red` | `#e2262c` | a cap: a needle, an antenna's tip; for a person, and only for a person, also a whole garment |
| `yellow` | `#e9c531` | a cap |
| `amber` | `#f2b332` | light: a lamp, a bulb |
| `green` | `#3a8a58` | light: a lit button, a lamp |
| `pink` | `#ff5d86` | light: a tube |
| `turquoise` | `#3fd0c2` | light: a tube |
| `letter` | `#f4efe2` | names and titles, engraved white |
| `skin-gray` | `#9ca5b1` | a person's skin in gray, Default's `steel`: plainly a face, never a flesh color |
| `skin-yellow` | `#ffcc4d` | a person's skin in yellow, an emoji's face with no skin tone as one flat value |
| `skin` | `#9ca5b1` | a person's skin when a sprite chooses no tone: the gray |
| `white` | `#f7ecd7` | the shared role, mapped onto `cream` |
| `gray` | `#8d8e88` | the shared role, mapped onto `steel` |
| `ink` | `#1d1b18` | the shared role, mapped onto `black` |

A light's gradient and its halo are written as hex, not as roles (see "Light" and "Known gaps in the engine"). The shared roles every scene names are mapped onto the enamels, so a scene written for another look still draws in this one.

## One ground and its shadow

Neomod has one look, the built-in style `neomod`: a plain slate blue enamel ground, `#5f7b86`, the panel itself, one flat color with no pattern. It has no twin, so there is nothing to switch to.

The look casts one hard shadow, straight down 6 px at 240 with no blur, at alpha 0.28 (`[shadow]` with `dy = -6`, `blur = 0` and `alpha = 0.28`). Every solid part throws it, and a part that moves throws its own as it moves.

The ground is a middle tone, so a lamp does not show as light against it: that is why a lit part always sits on a dark part of its own thing.

## Light

Light is the manner's one effect, and every kind is made from a stroke's `core`, clear colors and radial gradients.

- **A lamp** is a `disc` of a radial gradient, a hot near-white center in its color: amber is `{ stops = [[0, "#fff3cf"], [0.55, "#f2b332"], [1, "#e58a1c"]], radial = true }`, green `{ stops = [[0, "#e9ffe9"], [0.6, "#5fd08a"], [1, "#3a8a58"]], radial = true }`. Its halo is a larger disc of a radial gradient that ends clear, `{ stops = [[0, "#f2b33266"], [1, "#f2b33200"]], radial = true }`, and both say `shadow = false`.
- **A tube** is one stroke with a `core`: the color, and a narrower near-white line down it (`#fff0f4` in pink, `#fff3cf` in amber). Its halo is the same outline drawn again under it, wider and nearly clear (`#rrggbbaa`), once or twice.
- **A lit shape** is any outline painted with a lamp's radial gradient, as the clock's starburst is, over a halo disc.
- **A row of bulbs** is a line dashed into dots (`dash = [0.1, gap]` with round caps), with a `core` for each bulb's hot center and a wider dotted line under it for the halo. It is a light, never texture, and is drawn only where it is a thing's one lit part.
- **A lamp that is out is still there.** Its glass is drawn dark where the lit lamp was, `#6e5220` for amber, and the lamp and its halo stand over it.

## Shapes

- **A body is a `path` cut on a tilt**, its corners rounded by `radius`, standing on a board or plate of the same cut where the thing has one: a document is a cream sheet clipped to a putty board, a folder's front is cut on a bold tilt over its back, a chat is a tilted bubble.
- **A dial has its bezel**, a black ring round a cream face; hands are black, a needle may be a cap color.
- **Two figures.** A person, `dude`, is a console operator of the period: a maroon jacket cut wide at the shoulder, a cream shirt's V and a black tie, dark slacks, hair in one swept piece, the face every Neomod person wears, and his jacket's top button lit. A robot is a cream helmet with two lamps for eyes in a navy visor, a coverall with a number plate, steel arms, black boots under its hem, and no skin. A robot's face is hardware; a person's face is drawn ("People and animals").
- **Signs are lit legends.** A check, a cross and a heart are a tube of light bent into the sign, on a navy board cut on a tilt or on a navy heart; an arrow is a roadside sign's, its enamel in its paint, with a row of amber bulbs on a navy strip down the shaft. Each takes its paint through `paint`, which paints the tube or the enamel. The emoji `face` is a round in its paint with two lamps for eyes in black bezels over their dark glass, and a black smile: a sign, not a person.
- **Tech is a panel.** A chip is a navy package with brass pins and a green lamp in a bezel; a code console and a laptop are a putty case round a navy screen whose lines are lit in turquoise, the console's with an amber block for a cursor. Every device is drawn so: a putty case cut on a tilt round a navy screen, the screen the slot a scene fills and at rest plain navy glass with a glint, two short diagonal turquoise bands at its upper left, the second shorter, which is its lit part (lines of text stay on `code` and `terminal` alone), save a tablet, which shows a home screen of small steel tiles with a few lit, and a watch, which shows the time, a cream dial with twelve marks and black hands at 10:10 round an amber hub; a device shows the feature it is named by, a mouse its wheel and cord, a handset its two plain cups and a cord in one easy loop, laid on a slant, earbuds the two buds alone, one upright and one leaning across it, each a head on a long stem with a grille slit and no round on it, their case shown only in `closed`, a server its rack ears and vents, a microphone its grille in its yoke; a device with no screen carries a green lamp or turquoise tubes as its lit part, as the earbuds' case and the speaker's waves do, and a server's three lamps, which `blink` dims in turn, are one lit part, the row of them. A row of bulbs that has to keep its count at every size is drawn as one lamp disc a bulb, not as a dashed line (see "Known gaps in the engine").
- **An interface is lit in turquoise, and its siblings differ by their own.** A window and a browser are a putty case cut on a tilt with three black buttons in its bar over a navy pane, the slot `screen`, whose page is lit in turquoise, each told apart by what only it has, never by a different filling in the same frame: a window has a centered title, a steel sidebar with one row picked in cream and a grid of turquoise icons with their names; a browser has a steel tab strip with the open tab joined to a toolbar of back and forward arrows and a cream address field with its lock, over a page of a strip of links, a picture and text. A terminal is dark all through, a black case over a navy pane, with turquoise `$` prompts set in IBM Plex Mono, steel output and an amber block cursor. A line of text is a bar set to its board's tilt, `hood` or `steel` and unlit. **Where the word is the widget, it is a word**: a button's label, `OK`, and a field's typed text, `Hello`, are real `text` in the style's face, as a terminal's `$` and a badge's count are; prose, lists and output stay bars. The one lit part of a piece of interface is turquoise: a banner's sender tile in a black bezel, a field's focus tube and its caret, read as one lit field, a button's cap, a switch's track when `on`, a progress bar's fill, a menu's pick, an app tile's glyph of three solids on its navy tile, with a red badge and its count half off its corner, and the lamps of a pointer's head and a pointing hand's navy cuff. A switch is a toggle, a cream knob on its steel side in a navy channel, a ring on the dark half when off and a bar on the lit half when `on`. A banner comes from an app: its navy tile with the three solids and the red badge, a bold title over a body line, and a time stub at its top right. A progress bar is a barber pole, broad cream stripes on its turquoise fill, resting three fifths full. A menu is a navy title tab in a steel bar dropping a putty panel, with shortcut stubs at the right, a separator, a check and a submenu's chevron. A button's cap stands on a darker side drawn under it at the prop's root, which alone carries the shadow, and `press` sinks the cap onto it.

## People and animals

**A person is the console operator's build.** Enamel clothing cut with a silhouette, the body's garment cut on a slight tilt as every Neomod body is: a jacket wide at the shoulder, a sweater, a dress fitted at the waist, a vest over a shirt, a tee, each showing the one feature that names it, a neckline, a placket and its buttons, a pocket, a bib, a collar or a waist. A torso is no wider than about one and a half heads' height, and the legs are long enough to read as legs, so a person stands up off the ground rather than squatting on it. A garment near the slate ground's value takes the lighter or more saturated enamel of its family. A neck, hair as one piece, hands as discs, shoes as small slabs. Every solid part casts the one hard shadow straight down; a face's features cast none.

**Skin is one of two tones, gray or yellow, and never a flesh color.** Every person takes its skin through a `skin` param, painted `$skin` wherever skin shows (the face, the neck, the lids, the hands), whose default is the palette's `skin`, the gray; a sprite chooses the yellow with `with = { skin = "skin-yellow" }`, or the gray by name with `skin-gray`. One person's skin is one tone throughout.

**A person has a drawn face**, the same on every person, `dude` included: two black eyes under lids of skin, a brow raised, a mouth turned up at one end, Tooled's deadpan in enamel. Brows, lids and mouth are each one path, so a pose morphs them; the eyes are a part of their own, so `blink` closes them.

**Every figure has one lit part, on something dark of its own.** On a person it is a thing that shines, chosen from its accessory: a buckle, a clasp, a button, a pin, a pendant, a hair tie's bead, a watch face or one lens of the spectacles, small at full size. On an animal the lit part may be its eyes: the cat's two green lamps with black slits, the rooster's and the flamingo's amber eye in a black ring, the dog's amber tag on its black collar. A lamp is a radial gradient with a small halo behind it.

**People differ by clothes, hair and stance, not by face, and each is the same person in every style.** The cast's fifteen people, five pairs of a man and a woman and five drawn as neither, each keep the hair, the garment, the accessory and the rest stance of the identity table in `briefs/liven-rigged-cast-brief.md`, and the colors of its family map in Neomod's enamels: green `green`, red `red`, blue `blue`, yellow `yellow`, pink `rose`, cream `cream`, brown `bakelite`, dark cloth `hood` or `navy`, dark hair `black`, yellow hair `brass`, white hair `cream`. The one departure is the dude, whose jacket stays `maroon`, the color this manner names him by. Each takes its main color through a param of its own (`shirt`, `dress`, `jacket`, `top`, `shirt`, `dress`, `vest`, `cardigan`, `sweater`, `blouse`, and `hoodie`, `pullover`, `coat`, `sweater`, `overalls`), and stands with the stance the table gives it.

**An animal is a silhouette in profile**, cut enamel parts in one body color with caps of color, its parts told apart by their shadows: the wing over the belly, the near legs over the far legs in a darker tone. The cat stands with its head turned to us, so it can walk. Its face is plain but present.

**An animal rests in the pose that names it, and no two share a body.** The butterfly is seen from above with both pairs of wings spread; the snake from above in a broad S that fills its box, its head lifted and turned; the hummingbird is small in its box and hovers, wings raised, its throat its lit part. The duck is a mallard with a `bakelite` breast. The dog has a chest and a tucked belly on short legs, the horse, in `bakelite` with a `black` mane, a long neck and long legs, the rooster a bird's legs under its sickle tail: each its own body, never one quadruped or one bird recolored.

**A bird in the air casts the same shadow it casts perched.** The hard shadow is the enamel standing off the panel, not a shadow thrown on the ground below, so a flying bird's parts each throw it 6 px straight down as they move, the wings' over the body and the body's onto the panel just under it, and nothing falls on the ground beneath. A scene that wants a bird's height to read draws the ground and its shadow as things of its own.

**A near limb joins the body it grows from.** A near leg overlaps the body at its joint, so no ground shows between them and the animal reads as one. A gap of ground may part a head, an accent or a far limb from the body, never a near limb.

**Every figure is drawn ready to rig**, with the parts and joints of the built-in cast's people and animals.

**A member built from people draws them as their own files do, and one part of it is lit.** A bust, a crowd or a figure at a desk takes its person's head, hair and garment cut on the tilt from that person's file, at a larger size where the head is the subject; the people overlap as solid enamel parts, and the whole thing has one lit part, the adult's pin on a bust, the one pin in a crowd, a lamp on the desk worker's laptop. A hand alone is one piece in its skin, its creases thin seams, in a dark cuff with its lamp, the cuff on the hand's own lean. A hand is caught in the middle of what it does: its measures are taken from a real hand, its thumb bends only as a thumb bends, and no two of its fingers are the same length or stand at the same angle.

**The smaller forms drop the shadow and the halo and enlarge a thing's lamp**, so the lit part still reads at 48 and 24 px. A person's lamp is the exception: it stays no larger than the head's eye, so the face is still what reads. A person's small form is a bust, the hair's own shape over the face, with the hat or the bun where it has one, over the garment's shoulders cut on their tilt, and the lamp on a small `hood` round where the accessory is, or at the bust's lower edge, where the belt or the hand would be, when the accessory lies outside it; its mark is the same bust with the eyes, brows and mouth shed. An animal's small form is its own silhouette cut down, keeping the one feature that names it and its lit part.

## Plants

**A plant is enamel masses on a stem, with the hard shadow and no line.** A trunk is `bakelite` and a stem `green`, its crown, leaves and petals solid parts in their own enamels, every part throwing the one hard shadow straight down (rule 3), so a mass is told from the mass behind it by its color and by the shadow it casts onto it, as a wing is told from a belly. A plant keeps its own silhouette and is cut on no tilt, as the people and animals are; a pot under it is a body and takes the tilt. Every plant stands on one foot line, y = 114 in the 240 box, 6 units above its bottom edge, at rest and in every pose.

**A trunk is one piece widest at its foot**, tapering to the fork and splitting into its limbs, each limb one piece with its twigs, the left climbing into the crown and the right running out under it to a `perch`. A stem is a part with round ends, or a path that widens where a leaf leaves it.

**A crown is a few lobed masses, never discs.** A broadleaf crown is three lobed masses that overlap, one behind at the top and two side by side in front, each a scalloped outline of eight to ten shallow lobes; the back one is a deeper green (`#2c6b45`) behind `green`, and the two in front are parted from it by the shadow they cast. The line between a crown and a cluster of balls is the depth of the lobe: a lobe cut deep enough to be a half circle is a disc, and a crown of them is a cloud of balls, while a shallow lobe, a quarter of a circle or less, is a clump of leaves. The masses' edges overlap the limbs so nothing floats, and the twigs off each limb sit inside the crown's outline, seen only in `bare`.

**A leaf is one enamel piece with a point**, a lens or a teardrop, its midrib a thin `hood` seam where the leaf is large enough to carry one, as a hand's creases are seams. A petal is one piece repeated in a ring, and two rings of the same petal in two enamels, `yellow` over `orange`, are a head.

**A plant's lit part is its bloom, its fruit or a lamp-like bud.** A plant has no part that is on, so what is lit is what names it, and it sits on something darker than itself (rules 4 and 5): a sunflower's center is a lamp lit amber in a black bezel among its petals; a tree's fruit is three apples, each a lamp lit red with a small halo, on the dark green it hangs in, and in `blossom` the same three lamps lit pink; a bush's berries and a cactus's bloom are lamps the same way. The crown and the stem are never lit, and a pose that turns the season recolors the enamel (`autumn` to `orange`, `yellow` and `bakelite`, `blossom` to `rose` over `maroon`) and never adds a second light.

**A painted bloom is lit in its paint, or lit at its heart.** A flower, a tulip and a rose take their bloom's paint through a `paint` param, a daisy's `white`, a tulip's `pink` and a rose's `red` by default. A daisy's petals are enamel in the paint round a center lit amber in a black bezel, as the sunflower's is; a tulip's cup and a rose's head are themselves the light, a gradient in the paint with a soft glow about it, the back petal or the outer ring a darker tone of it. A plant with no bloom lights the part that names it, and only one: a mushroom's cap lit red from within with a halo, its cream spots unshadowed on it; a potted plant's pilot lamp lit amber in the pot's rim band; a dewdrop lit turquoise on grass and on a leaf; a fern's young curled frond at its foot; a sprout's first bud between its seed leaves.

**A bud and a wilt are poses of the bloom, and the light goes with it.** `bud` hides the open head and shows a shut one in its place, in green enamel sepals, the leaves held up, so the bud is unlit; `wilt` hangs the head face down from its neck, the stem bent over and the leaves drooped, a tulip's and a rose's glow gone, the tulip's front petals parted and the rose's outer petals dropped to the ground. Both change only opacity, color, tilt and scale, so a scene goes from one to another by `[[go]]`. A leaf's `autumn` turns its blade `orange` and folds its tip down.

**A plant is rigged as a body of parts, each jointed low on it** ("Rigging and motion"): the whole plant in its `stem`, jointed at its foot on the foot line, each leaf where it leaves the stem, a `bloom` at its neck, a tree's limbs at the fork and each mass of its crown a part of its own inside the `crown`, so `sway` leans the trunk from its foot, the limbs and the crown a beat behind and each mass later and a little further, the top one last, and the overlap holds at every lean so a crown never tears; each mass's shadow follows it. `grow` rises from the foot by scale, the stem first and the crown opening over it. A gesture can only dim what it plays on, so a leaf that `shed` drops rests behind the crown's lower edge, drawn before it and hidden by it, and is carried down, faded out near the ground and brought home unseen.

**The smaller forms drop the shadow and the halo and enlarge the lamp, and are the plant's own silhouette cut down, never a pile of discs.** At 48 px a tree is its trunk and fork under one lobed outline, the three masses' outline cut down, with its apples larger lamps; at 24 px a thick trunk under the lobed outline and one lamp. A sunflower is its head of fewer petals round a larger lamp on its stem, then a round of petals round the lamp on a stem.

## Faces

Titles are set in IBM Plex Sans Condensed Bold, the style's face (`[type] font = "IBMPlexSansCond-Bold"`), for the signs' block capitals. Names under things are small engraved capitals, white, widely spaced: IBM Plex Sans Medium capitals tracked 240 where a scene sets them as its own text.

## Sizes

Neomod was settled at 240 px, and that is its first register. A member has up to three forms, each drawn in the full form's 240 units, so a form is a redrawing rather than a scaling:

- **Full**, at 96 px and up: every part, every lamp with its halo, the cast shadows, the name under it. Below 160 px the fussiest parts are shed with `shed_below`, as a robot's hands and the engraving on its number plate are.
- **Small**, under 80 px, drawn at 48: the body, one or two parts and the lit part, larger. No halo and no cast shadow. A document keeps its clip and lamp and two lines; a gear's green center grows; a person is a bust with its lamp no larger than its eye; a clock loses its hours and keeps two heavier hands and a larger starburst; a lock's keyhole grows; a robot loses its antenna and plate; a rocket's flame is one heavier tube.
- **Mark**, under 32 px, drawn at 24: the body's silhouette and the lit part as large as it goes. A document is a cream board, the clip with its lamp and one orange line; a folder its two parts and a green lamp on a navy round; a chat a bubble and three bulbs; a clock a plate, a face, two hands as one stroke and the starburst; a lock a body and a round lamp; a gear a wheel, a navy hub and a green lamp; a person a bust, its hair over its face over its garment, and its lamp; a robot a helmet with two eyes over a coverall; a rocket fins, hull, nose, a lamp and a lit drop for a flame.

**The lit part is held in pixels, never under about 4 px across, and the smaller the thing, the fewer its parts.** The tilt of a body survives to 24 px and is kept: it is what still says Neomod when nothing else is left.

| | Large | 96 px | 48 px | 24 px |
|---|---|---|---|---|
| Parts | every part | every part, the fussiest shed below 160 | the body, one or two parts, the lit part larger | the silhouette and the lit part |
| Halo | yes | yes | none | none |
| Cast shadow | 6 px | 2.5 px wanted | none | none |
| Lit part | as drawn | as drawn | larger | as large as it goes, at least 4 px |
| Name | 19 px | 10 px | none | none |

A cast member's file says it as Default's and Tooled's do (`docs/liven.md`, "A cast member's sizes"): its own `[[shape]]` is the full form, with `height = 240` and `lines = "scale"`, and `[form.small]` with `under = 80` and `[form.mark]` with `under = 32` each give their own shapes, drawn in the same 240 units. A sprite asks for its height with `size`, and the engine picks the form. `lines = "scale"` is needed though the manner has no line, because a corner's radius follows the sprite's size only with it. A small form and a mark say `shadow = false` on every shape, since the shadow does not shrink with the thing (see "Known gaps in the engine").

## The label

A thing carries its name under it at 96 px and up, as `label = true` on a sprite draws it: the cast member's `label` word in capitals, tracked 240, in `letter`, as the look's `[label]` says (`case = "upper"`, `tracking = 240`, `color = "letter"`). Below 96 px there is no name.

## Wobble

0, the style's `[drawing] wobble`, which is the only key Neomod's `[drawing]` sets, since the manner has no line. Hardware stays true while it moves: what gives a moving thing life here is its light, not a bent outline.

## Rigging and motion

Each moving part is a separate shape with its pivot where it turns: a clock's needles at the hub, a lock's shackle at its foot, an arm at the shoulder, a rocket's flame at the engine's bell, a folder's front at its hinge, a gear's wheel and hub about the center. Each carries an `id` that names it, so a scene's acts and formulas can reach it as `<use>/<id>`. A thing moves by those parts and nothing else:

- **A part turns about its own pivot**: the needles, the gear as one wheel, a robot's waving arm.
- **A part slides along its own line**: a lock's shackle lifts out of the body and drops back.
- **A part swells from where it leaves the body**: a rocket's flame flickers by its scale.
- **A light comes on and goes out.** This is the motion Neomod has that Default and Tooled do not. A clock's starburst comes on and breathes, a gear's green center glows as it turns, a chat's three bulbs light one after another as someone typing, a lock's keyhole goes dark while the shackle is up, and a robot blinks. A light goes out by the `opacity` of the lamp and its halo over the dark glass beneath them.

The hard shadow follows each moving part, since a part is its own shape.

A member that moves is rigged in its file: its parts, `[group.<name>]` each with the `joint` it turns about, its poses, its gestures and its slots (`docs/liven.md`, "Rigging a member"). A rigged member is drawn to these rules:

1. Each part that moves is its own shape or group, never one path with another.
2. A limb is a part with round ends, or a part that overlaps its neighbor at a round joint, so a turn opens no gap; the overlap is a rule of draw order as much as of shape.
3. A face's brows, lids and mouth are single paths, so a pose morphs them.
4. A part seen hinged from the front is drawn foreshortened, with few lines running across the fold, or its outline morphed by `d`. An eye's lid is a part of its own clipped to the white, which `closed` brings down by its group's `at`, with a lash line across its edge so a shut eye reads as an eye.
5. Neomod has no light edge: a part is told from what lies behind it by its enamel's color, and by the hard shadow it casts as it moves.
6. The full form is rigged; the small and mark forms rest.
7. A limb bends wherever a real one does. A person's arm is an upper arm at the shoulder, a forearm at the elbow and a hand at the wrist; its leg is a thigh at the hip, a shin at the knee and a foot at the ankle, the shoe the foot's. An animal's leg is a thigh at the hip and a shin at the joint mid-leg, which holds the paw or the toes. A member is never given a limb in one stiff piece.
8. `walk` is one stride: a leg sweeps back planted at an even pace, its shin turned back against it so the foot stays level, and comes forward with its knee bent, the other leg half a stride behind, while the body sinks a little as the legs spread so the planted foot stays on the ground. A person steps toward the right and an animal the way it faces; an arm that rests on a hip or holds a thing does not swing. A gait that carries the member along states its `stride`, the px one play carries it drawn at 240, worked out from the leg that makes it, so a scene carries the sprite that far each `span` and the planted foot does not slide.
9. A bird flies by its two wings, each a part that turns at the shoulder. The far wing is drawn behind the body in an enamel the near wing is not (`steel` behind `maroon` or `navy`, `black` behind the flamingo's `pink`), hidden by the body at rest, so the two tell apart in the air by color and by the near wing's shadow on the far. A wing's folded and spread outlines are written along the one line out from the shoulder, so the morph between them in `flight` never twists. `flight` lays the body as the bird flies (level, tipped up to hover, stretched out), `fly` is one beat a scene plays with a count, and `take-off` and `land` are played as a go starts. Where turning a part cannot carry it where flight needs it, as a flamingo's S of neck drawn out level, the pose morphs the part by `d` and moves the parts at its end by `at`. A beak is two halves, the lower the part `mouth`, hinged at the gape, so `sing` opens it. The lit eye goes with the head wherever flight carries it.
10. An animal moves by its own gait, every limb taking part, and a gait is judged as a strip of frames rather than as a file. Four legs step in their real order: the horse's walk four beats a quarter apart, the turtle's crawl in diagonal pairs, the far legs `black` behind the near, each leg's shadow falling on the one behind it as it swings. Where a foot is down for more or less than half the stride, as in a gallop, its leg's tilt is a triangle written as `swing` accents whose sizes are its harmonics; where the gait is uneven by nature, a hop or a leap, `body` takes a horizontal `by` against the even carry, so the feet stand still while they are down. A swim runs a wave down the body to the tail with the fins working, and a slither runs humps down a body of rounds, each round a part of its own (`segment-1` behind the head), its `stride` the speed the humps travel back so each stands still on the ground. A body of many rounds casts one shadow: an under-layer of rounds carries it, and the rounds painted over them cast none, so the tube reads as one enamel piece rather than a string of beads. A stack of like parts that make one thing casts one shadow the same way, from its foot: a database's three discs touch at rest and only the lowest rim throws it, so the cylinder reads whole. A butterfly's wings beat by a two-number `scale` through edge-on; a rest cannot be restated by a pose, so its far wings are drawn already leaning back from the near. The lit eye goes with the head through every gait.
11. A thing on a screen moves by what it does, along its board's tilt. A fill that grows along a track is posed by its own `size` and `at`, never a scale, so its round end stays round, each pose's `at` climbing the tilt with the fill's middle, and its `empty` pose puts the part out too, so no sliver is left. A line that lengthens as it is typed is jointed at its left end and grown in overlapping steps of a two-number `scale`, the cursor riding its end. A pointer and a pointing hand are jointed at the point that clicks, so `click` dips them there. A gesture only goes out and back, so a step that should stay, as a menu's pick moved to another row, is a pose; `choose` steps the pick down a row along the tilt and back with a flash, and `launch` hops an app tile twice.

Every member shares a name with the built-in cast and carries its rigs, the same parts, slots, poses, gestures and params under the same names, so a scene written for `folder` or `laptop` in another style plays the same in `neomod` (`docs/liven.md`, "The built-in cast's rigs"; `Tests/LivenKitTests/CastRigTests.swift` holds them in all three styles). Where Neomod's drawing has no shape a part needs, the least is drawn that gives it one: the robot's boots, which its legs swing. The `rocket` flies up and to the right: it is written standing on its tail and its part `mark` turns the whole of it 45 degrees, its part `flame`, hung at the bell, is put out by pose `off` and lit again by a go back to `rest`, and `flicker` makes the flame leap. The `gear` has a part `wheel` that `turn` moves on by one tooth and back, and that a scene keeps turning by reaching it as `<use>/wheel`.

**A lit part is not a pose.** Each member's lit part is its signal, and it is on at rest in every form. A light coming on or going out is a scene's own act on the lamp and its halo, as `Examples/neomod.liven`'s pilot lamp is, and only the members whose contract names it carry `lit`, `chip`, `microphone`, `webcam`, `goggles`, `bulb` and `brain`: the chip's, the microphone's and the webcam's lamp, on at rest, at full with its light out round it, the goggles' glass glowing from within, the bulb's lamp, on at rest, at full with its halo and its rays out round it, and the brain's folds in the lit color. The emoji `face`'s `blink` puts its eyes out over their dark glass, and the rocket's `off` puts out its flame.

## What Neomod does not do

- No outline and no light edge. Nothing is drawn in line but a tube of light.
- No wobble, no stitching, nothing made by hand. Every edge is true.
- No gradient ground. A ground is one flat color; gradients are for a lamp and its halo only.
- No print effects: no grain, no overprint, no color off its register.
- No lettering from a sign: no script, no letters on discs. Names are engraved capitals.
- No light on a light part. A lamp or a tube sits on something dark, or it is not lit.
- No more than one lit part to a thing but a flame, and no more than one starburst to a sheet.
- No rectangle where a tilt will do, and no tile under every thing: a thing has its own silhouette.
- No screws, rivets or rows of bulbs added as texture, and no halo that reaches far from its lamp.
- No crown of discs: a crown is lobed masses, and its lobes are shallow.

## Known gaps in the engine

Each is something the manner wants and the engine does not give. Each is listed here, not worked round.

- **No glow.** Nothing blurs a shape or a line. A halo is stacked clear strokes, which shows as steps at 240 px and costs two or three shapes a tube. A radial gradient is a smooth halo only for a disc.
- **A shadow falls straight down.** `[shadow]` has `dy`, `blur` and `alpha` and no `dx`, so the raking shadow of hardware lit from one side is drawn falling straight down. It is also one black for every part and ground.
- **A halo is a color written out.** A clear color is `#rrggbbaa` and cannot be a palette role, so every halo and every lamp's gradient names its color again as hex, and would not follow a change to the palette.
- **The cast shadow does not follow a thing's size.** `[shadow] dy` is one offset in frame pixels, so a member drawn at 96 px casts the 6 px shadow of a 240 px thing, two and a half times too deep, and a small form and a mark turn their shadows off shape by shape with `shadow = false`. The `[drawing]` table, which gives a line its width by size, has no row for a shadow.
- **A cast member's name casts the style's shadow.** `label = true` draws the name as a shape that takes the style's shadow, so in a look with a hard shadow every name is doubled. A `[label]` has no `shadow` key.
- **A cast member's name is set in the style's one face.** `[label]` sets case, tracking and color, not a face, so a cast member's own name is set in Plex Sans Condensed Bold, not the engraved Plex Sans Medium, without making Medium the face of every title too.
- **A row of bulbs dashed from one line keeps no count.** One bulb of the row cannot be lit alone; the row comes on only in order along the line, by `draw`. And the dashes do not hold their place as a member shrinks: an arrow's five bulbs drawn as one dashed line showed as three at 96 px and fell off the strip they stood on at 48. A row that has to keep its count is drawn as one lamp disc a bulb.
- **A member in this manner loads only in a look that has its roles.** `hood`, `plate`, `black`, `brass`, `maroon` and the rest are this palette's own and are not laid under other styles, so Neomod's cast is drawn only by a scene in `neomod`, and a member checks only with `--style neomod`.
- **A rect's or a path's radius scales only under `lines = "scale"`.** A cast member with no line still has to say it for its rounded corners to shrink with it.
- **A smaller form cannot reuse the full form's parts.** A form's shapes stand in the use with no parts, so a person's bust, which is its full head drawn larger, writes each piece of the head again with its place and size worked out by hand, and a change to the head is made twice. There is no way to say "these shapes of the full form, scaled about this point".

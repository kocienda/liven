# Default: Liven's own drawing manner

Default is the manner of the look a new scene is drawn in. It is neutral and technical: clean geometry and flat color, the opposite of Tooled's warm hand. Nothing in it is struck, stitched, cut or wobbled. A thing is a few flat pieces parted by an even gap of ground where they are separate things, and the gap is the only line it draws; one body's own parts touch, so a thing always reads whole. It asks for nothing the engine does not have, and because every part that moves is already a piece of its own, its things are drawn to be rigged.

Default is in the product as the style folder `default/` the engine carries (`docs/liven.md`, "Style folders"): its one look `default`, this text as its `manner.md`, its `manner.toml`, and its `starter.toml`, the tag New Cast Member… writes in a scene in it. In its `props/` it carries the built-in cast, the same 160 members as Tooled's (`docs/tooled.md`), each drawn in this manner and rigged the same as Tooled's, with the same parts, slots, poses, gestures and params (`docs/liven.md`, "Rigging a member"). It is first in the fallback chain, so a scene in any style that lacks a member draws Default's, and a new member is drawn in this manner from the rules here. The assistant is sent this text for a scene in `default`. The drawings the manner was settled on are kept as reference in `spikes/drawing-manner/default/`: `sheet.liven` (eight things at 240 px), `sizes.liven` (each in its three forms), `motion.liven` (six things moving by their own parts) and their cast members. Nothing in Liven reads from the spike; the rules are all here.

## The rules

1. **A thing is a few flat pieces.** Each piece is a square or rounded tile, a round, a half or quarter round, a pill, or a tile with a corner cut on the diagonal. At 240 px a piece measures 54, 114, 174 or 234 px across: whole cells of the 60 px grid less the gap. A tile's corner radius is 12, a dot or a pill is fully round, and a speech bubble is rounder (56).
2. **The gap is the only line, and it parts things, never one body.** Between two separate things, a strap and its case, a key and its plate, a cord and the cup it leaves, there is an even 6 px of ground at 240 px. The gap draws the parts, so there is no outline. A body's own parts touch or overlap with no ground between them and are told apart by tone, `paper` against `steel`, `signal` against `blue-dark`: a mouse's buttons and its shell, a paper plane's two wings at the fold, a microphone's head, band, yoke and stem, a bubble and its tail, a horn and its handle. A gap through one body breaks it into islands, and a thing broken so reads as several things. On screen a gap is never less than 2 px: a small form widens its gaps in its own units to keep them (see "Sizes").
3. **One grid.** A thing is laid out on a 60 px grid, and the ground is plain: one flat color with no rule drawn on it, so the grid is the drawing's alone. In a 1920 by 1080 frame that puts a 240 px thing's center at 30 past a multiple of 60.
4. **Mostly neutral, one signal color.** A thing is drawn in `paper`, `steel` and `graphite` and carries one signal color, the part that says what it is for: the hour gone by on a clock, the keyhole of a lock, the hub of a gear, the last line of a document. A flame is the one second color allowed, since a flame is its own signal.
5. **No line, no light edge, no shadow.** No piece has a stroke. Nothing has `edge = true`. Every piece says `shadow = false`, so it stays flat in a style that casts one. A thing that is only a line, a sound's waves off a megaphone or a mark of motion, is a filled band with round ends, a piece like any other.
6. **True moving and at rest.** The style's wobble is 0. Pieces stay flat and true while they move: the even gap is what keeps a moving part legible against the parts that stand still, and a bent outline would blur it.
7. **A moving part is a piece of its own.** Anything that moves is its own shape or group, pivoting where it would turn, with an `id` that names it (see "Rigging").

## The palette

| Name | Value | Used for |
|---|---|---|
| `paper` | `#fbfcfd` | the light neutral: sheets, faces, a rocket's body |
| `steel` | `#9ca5b1` | the middle neutral: frames, tabs, fins, metal |
| `graphite` | `#363d48` | the dark neutral: bodies, marks, hands, heads |
| `letter` | `#363d48` | names and titles |
| `signal` | `#2f6bd8` | the house accent, the same as `blue` |
| `blue` | `#2f6bd8` | a signal color |
| `blue-dark` | `#2252a8` | the darker blue |
| `teal` | `#1a9e9a` | a signal color |
| `green` | `#2a9a5c` | a signal color |
| `amber` | `#f0a531` | a signal color |
| `amber-dark` | `#b97a17` | the darker amber |
| `yellow` | `#f2c530` | a signal color |
| `orange` | `#e8722c` | a signal color; a flame |
| `red` | `#dd4338` | a signal color |
| `pink` | `#de5682` | a signal color |
| `violet` | `#7457d8` | a signal color |
| `white` | `#fbfcfd` | the shared role, mapped onto `paper` |
| `gray` | `#9ca5b1` | the shared role, mapped onto `steel` |
| `ink` | `#363d48` | the shared role, mapped onto `graphite` |
| `skin-gray` | `#9ca5b1` | a person's skin in gray, the same as `steel` |
| `skin-yellow` | `#f7c23e` | a person's skin in yellow, an emoji's with no skin tone |
| `skin` | `#9ca5b1` | the skin a person takes unless a sprite says otherwise: the gray |

One signal color to a thing, from the signal colors; the shared roles every scene names are mapped onto the neutrals, so a scene written for another look still draws in this one. The three skin roles are a person's, never a thing's: no person has a flesh color, and a person is gray or yellow (see "People and animals").

## One ground

Default has one look, the built-in style `default`: a plain warm taupe ground, `#857d75`, one flat color with no rule, and a second ground a scene may take, a light cool gray, `#cfd6dd`. Nothing casts a shadow, and type is set in IBM Plex Sans Bold. It has no twin, so there is nothing to switch to.

The look `default` held before it was redrawn, a dark ground of dots in the system's colors, is the carried look `liven`. A scene that names `liven` draws in it as it did; it is loaded by that name and never offered, and New writes `default`.

Default's own roles, `paper`, `steel`, `graphite` and `signal`, are laid under every style's own, after Tooled's palette, so a member drawn in them loads in any look. A style's own role of the name still wins.

## Sizes

Default was settled at 240 px, and that is its first register. A member has two forms at most, each drawn in the full form's 240 units, so a form is a redrawing rather than a scaling. The full form is always drawn and is the one form a member must have. A small form is drawn only for a member whose full form fails shrunk to 48 px, and it serves every height under 80, 24 px included. The mark is no longer required: the sizes sheets of the whole cast (`liven sheet --sizes`, 2026-11-28) showed a small form at 24 px reading as well as a mark at 24, and often better, since it keeps the face and the feature the mark drops. The marks the cast carries stay in their files until the tuning round says which go; a new member is drawn with no mark.

- **Full**, at 80 px and up, and at every height for a member that holds shrunk: every piece, the 6 unit gap, the name under it at 96 and up. On the sheets the horse, the tree, the sunflower, the owl, the camera, the calendar, the bell, the battery, the bug, the cursor and the database hold at 48 with no second drawing.
- **Small**, under 80 px, drawn at 48 and read down to 24: pieces parted by 12 units, the fussiest pieces shed or merged. A document's fold and top strip become one sheet, a folder's tab one piece, a clock keeps one hand, a lock's keyhole is a round, a gear's hub shrinks so ground still rings it, a person is a bust, its hair over its face over its garment. Every person needs one, since a standing figure at 48 px is a sliver; so do the browser, the menu, the keyboard, the server, the cart, the chip, the desktop and the crowd, whose full forms are noise at 48.
- **Mark**, under 32 px, drawn at 24, in the members that still carry one: pieces parted by 20 units, one or two pieces and the signal color. A document is a sheet and one blue line, a chat a bubble and its tail, a clock four quarters whose gaps are the hands, a gear a wheel whose hole is its hub. Not drawn for a new member.

**The gap is held in pixels, never below 2 at 48 px and up, and the smaller the thing, the fewer its pieces.** At 24 px the small form's 12 unit gap is 1.2 px, which the sheets show still parts the pieces.

| | Large | 96 px | 48 px | 24 px |
|---|---|---|---|---|
| Gap | 6 px | 2.4 px | 2.4 px (12 units) | 1.2 px (12 units), or 2 px (20 units) in a kept mark |
| Pieces | every piece | every piece | every piece, or the small form's where the full fails | the small form's, read small |
| Name | 19 px | 10 px | none | none |

A cast member's file says it as Tooled's do (`docs/liven.md`, "A cast member's sizes"): its own `[[shape]]` is the full form, with `height = 240` and `lines = "scale"`, and `[form.small]` with `under = 80` gives its own shapes, drawn in the same 240 units, as does the `[form.mark]` with `under = 32` a member still carries. A sprite asks for its height with `size`, and the engine picks the form with the smallest `under` above it. `lines = "scale"` is needed though the manner has no line, because a tile's radius follows the sprite's size only with it (see "Known gaps in the engine").

## The label

A thing carries its name under it at 96 px and up, as `label = true` on a sprite draws it: the cast member's `label` word in capitals, tracked 160, in `letter`, 19 px tall at 240 px and 10 px at 96, read linearly between, and set in the style's face, IBM Plex Sans Bold. Below 96 px there is no name.

## Faces

Titles are set in IBM Plex Sans Bold, the style's face. A scene may set a technical caption in IBM Plex Mono Medium (`font = "IBMPlexMono-Medm"`), in capitals and tracked 160, as the sheets the manner was settled on set their names.

## Rigging

Each moving part is a separate shape or group with its pivot where it turns: a clock's hands at its center, a lock's shackle at its foot, a person's arm at the shoulder, a rocket's flame where it leaves the body, a folder's front at its hinge. Each carries an `id` that names it, so a scene's acts and formulas can reach it as `<use>/<id>`. The pieces-and-gaps manner makes this natural: a part that moves is already a piece of its own, parted from the rest by ground.

A member that moves is rigged in its file: its parts, `[group.<name>]` each with the `joint` it turns about, its poses, its gestures and its slots (`docs/liven.md`, "Rigging a member"). A rigged member is drawn to these rules:

1. Each part that moves is its own piece, never one path with another.
2. A limb is a piece with round ends, or a piece that overlaps its neighbor at a round joint, so a turn opens no gap; the overlap is a rule of draw order as much as of shape.
3. A face's brows, lids and mouth are single paths, so a pose morphs them.
4. A part seen hinged from the front is drawn foreshortened, with few lines running across the fold, or its outline morphed by `d`. An eye's lid is a part of its own clipped to the white, which `closed` brings down by its group's `at`, with a lash line across its edge so a shut eye reads as an eye.
5. Default has no light edge: a part is told from what lies behind it as every piece is, by the gap of ground around it.
6. The full form is rigged; the small and mark forms rest.
7. A limb bends wherever a real one does. A person's arm is an upper arm at the shoulder, a forearm at the elbow and a hand at the wrist; its leg is a thigh at the hip, a shin at the knee and a foot at the ankle, the shoe the foot's. An animal's leg is a thigh at the hip and a shin at the joint mid-leg, which holds the paw or the toes. A member is never given a limb in one stiff piece.
8. `walk` is one stride: a leg sweeps back planted at an even pace, its shin turned back against it so the foot stays level, and comes forward with its knee bent, the other leg half a stride behind, while the body sinks a little as the legs spread so the planted foot stays on the ground. A person steps toward the right and an animal the way it faces; an arm that rests on a hip or holds a thing does not swing. A gait that carries the member along states its `stride`, the px one play carries it drawn at 240, worked out from the leg that makes it (twice the thigh times the sine of its sweep, a step), so a scene carries the sprite that far each `span` and the planted foot does not slide.
9. A bird flies by its two wings, each a piece that turns at the shoulder. The far wing is drawn behind the body in a color the near wing is not (`graphite` behind `steel`, `paper` behind `graphite`), hidden by the body at rest, so the two tell apart in the air without an edge. A wing's folded and spread outlines are written along the one line out from the shoulder, so the morph between them in `flight` never twists. `flight` lays the body as the bird flies (level, tipped up to hover, stretched out), `fly` is one beat a scene plays with a count, and `take-off` and `land` are played as a go starts. Where turning a part cannot carry it where flight needs it, as a flamingo's S of neck drawn out level, the pose morphs the piece by `d` and moves the parts at its end by `at`. A beak is two pieces, its lower half the part `mouth`, hinged at the gape, so `sing` opens it.
10. An animal moves by its own gait, every limb taking part, and a gait is judged as a strip of frames rather than as a file. Four legs step in their real order: the horse's walk four beats a quarter apart, the turtle's crawl in diagonal pairs, the far legs in a second color behind the near (`steel` behind `graphite`). Where a foot is down for more or less than half the stride, as in a gallop, its leg's tilt is a triangle, rising evenly while the foot is down and falling back quicker while it swings, written as `swing` accents whose sizes are its harmonics; where the gait is uneven by nature, a hop or a leap that pushes, flies and lands, `body` takes a horizontal `by` against the even carry, so the feet stand still while they are down. A swim runs a wave down the body to the tail with the fins working, and a slither runs humps down a body of rounds, each round a part of its own (`segment-1` behind the head), its `stride` the speed the humps travel back so each stands still on the ground. A run of rounds that make one body overlaps with no gap of ground between them, as a near limb overlaps the body it grows from. A butterfly's wings beat by a two-number `scale` through edge-on, so the flat wing in profile reads as a beat; a rest cannot be restated by a pose, so its far wings are drawn already leaning back from the near. A leg drawn up into a shell goes in under it, its pieces drawn behind.
11. A thing on a screen moves by what it does. A fill that grows along a track is posed by its own `size` and `at`, never a scale, so its round end stays round, and its `empty` pose puts the part out too, so no sliver is left. A line that lengthens as it is typed is jointed at its left end and grown in overlapping steps of a two-number `scale`, the cursor riding its end. A pointer and a pointing hand are jointed at the point that clicks, so `click` dips them there. A gesture only goes out and back, so a step that should stay, as a menu's pick moved to another row, is a pose; `choose` steps the pick down a row and back with a flash, and `launch` hops an app tile twice.

## Devices

**A device is neutral pieces and one signal, and shows the feature it is named by.** Its case is `paper`, the parts held or worn (a strap, a band, a bud, a cord) `steel` or `graphite`, and its signal is the part that says it is on: a lamp, a cap, a wheel, a lit screen. A screen is a `graphite` piece the device's `screen` slot is clipped to, and at rest it is the signal as plain glass with a glint, two short pale diagonal bands at its upper left, the second shorter, until a scene fills the slot; a tablet shows a home screen instead, a grid of small tiles on `graphite` glass, a few in the signal. Paired parts, two cups or two buds, are told apart by the gap, never by a second color; a row of lamps, as a server's three bays carry, is one signal said three times. A watch is the exception to a screen's stand-in: it shows the time, a round `graphite` dial with twelve ticks and `paper` hands at 10:10 round a `signal` pin, since a watch that shows no time is no watch. A thing on a cord shows its cord, a `graphite` band curling away: a mouse's from its front, a handset's in one easy curve from the end of its handle below the mouthpiece, never from the cup's middle, its cups plain. Earbuds are the two buds alone, large, one upright and one leaning across it, each a head on a long stem with a grille slit and no round on it; their case shows only in `closed`. A chip has four pins a side and four short traces, one in from each side with one square bend to a pad.

## The interface

**A window is the screen's own pieces, and its siblings differ by their own.** A window, a browser and a terminal each have a title bar with three buttons over a pane, the slot `screen`, and each is told apart by what only it has, never by a different filling in the same frame. A window is a `steel` bar with a centered title over a `paper` pane split into a `steel` sidebar of rows, one picked in `signal`, and a grid of `graphite` icons with their names. A browser has tabs across its top, the open one running down into a toolbar of back and forward arrows and a `paper` address pill with its lock, over a page of a nav strip, a `signal` picture and `steel` bars. A terminal is dark all through, its bar `graphite` too, with a `green` `$` prompt set in IBM Plex Mono, a `paper` command, `steel` output and a `green` block cursor; it alone takes `green` for its signal, which is what sets it apart from the other two.

**A line of text is a pill**, a `rect` of radius half its height: a title `graphite`, a body line `steel`, and on a `signal` piece a `paper` pill. **Where the word is the widget, it is a word**: a button's label, `OK`, and a field's typed text, `Hello`, are real `text` in the style's face, as a terminal's `$` and a badge's count are; prose, lists and output stay pills. A field, a banner, a button and a menu are `paper` pieces, and the one `signal` is what the thing does: a button's cap, a field's focus ring and caret, a banner's sender tile, a switch's track when `on`, a progress bar's fill, a menu's pick and an app's tile. A switch is a toggle, a `paper` knob on its `steel` side in a `graphite` channel, a ring on the dark half when off and a bar on the lit half when `on`, so its state reads without color. A banner comes from an app: its tile with the three solids and the `red` badge, a bold title over a body line, and a time stub at its top right. A progress bar is a barber pole, broad diagonal stripes in its fill, resting three fifths full. A button's cap stands on its depth, a `blue-dark` piece of the cap's own shape set behind it and showing below as its side, touching it with no gap, so the button reads as a thing that can be pressed; Default has no shadow, so this side is its shadow, and `press` sinks the cap down onto it. A field stands alone, with no caption over it. A menu is a title in a `steel` bar dropping a `paper` panel, with shortcut stubs at the right, a separator, a check and a submenu's chevron. An app's tile carries a stand-in glyph of three plain solids, a triangle, a circle and a square in `paper`, that names no app, and a `red` badge with its count half off its corner: the one second color in the interface, because a badge is red. A pointer is one `graphite` piece, and a pointing hand one flat piece in its `$skin` with no cuff, since a cuff parted by a gap reads as an underline.

## People and animals

**A figure is cut shapes of what it wears and what it is, never pills.** A person is clothing with a silhouette (a sweater, a dress, a vest over a shirt, a jacket with its shirt's V and tie, a tee and shorts), a neck, hair as one piece, bare hands and feet or shoes. Each garment is flat, parted from the next garment, from bare skin and from the head by the even gap of ground; within one garment its parts touch and are told apart by tone, so a hem is a change of tone that touches, never a band floating under it. The whole body reaches the shoes: a shoe touches its leg. Each person's clothes show the one feature that names the garment, a neckline, a placket and its buttons, a pocket, a bib, a collar or a waist. A limb is a straight piece with rounded ends where the arm or leg shows; a sleeve is a piece of the garment that covers the arm's top.

**Skin is gray or yellow, and a sprite chooses.** No person has a flesh color. Every person takes its skin through its `skin` param, `skin = "skin"` in `[params]`, and paints its face, ears, neck, hands and any bare limb `$skin`. The palette's `skin` is the gray, `skin-gray`, which is `steel`: lighter than `graphite`, so the head is no longer a dark round, and darker than the ground, so the face never melts into it. A sprite asks for the other tone with `with = { skin = "skin-yellow" }`, and a scene changes all its people at once by setting `skin` in its `[style]` overrides. The three roles are laid under every style, so a person loads in any look.

**Every person shares one head and one face.** Hair as one piece over a face of skin, parted by the gap; two `graphite` eyes under heavy lids of skin; one brow raised; a mouth turned up at one end. It is Tooled's deadpan said in flat pieces: emotionless, never missing. Brows, lids and mouth are each one path, so a pose morphs them, and the eyes are a part of their own, so `blink` closes them.

**People differ by clothes, hair and stance, not by face, and each is the same person in every style.** The cast's fifteen people, five pairs of a man and a woman (`boy` and `girl`, `dude` and `gal`, `gent` and `lady`, `grandpa` and `grandma`, `neighbor-man` and `neighbor-woman`) and five drawn as neither (`kid`, `adult`, `relative`, `elder`, `neighbor`), each keep the hair, the garment, the accessory and the rest stance of the identity table in `briefs/liven-rigged-cast-brief.md`, and the colors of its family map in Default's roles: green `green`, red `red`, blue `blue`, yellow `yellow`, pink `pink`, cream `paper`, brown `amber-dark`, dark cloth and dark hair `graphite`, white hair `paper`. Default spends its wider palette in four places where Tooled repeats a color: the lady's dress is `teal`, the neighbor's overalls `blue-dark` as denim, the neighbor-woman's blouse `orange` and the adult's pullover `violet`. A person's main garment takes its color through a param of its own. A person stands with the stance the table gives it: arms down, hands on the hips, or one hand on a hip; the elder, the grandpa and the grandma rest with their stick, cane and handbag in hand. A child is the same head at full size on a body two thirds as tall.

**An animal is a true silhouette in profile**, one body color and one small accent: a `red` collar on an `amber-dark` dog, a `red` comb and wattle on an `orange` rooster with its `blue-dark` sickle tail, `amber` eyes on a `graphite` cat, a `pink` flamingo with a `paper` beak and a `red` wing that touches its body. Its face is plain but present: an eye, a brow, a nose or a beak. Where the profile leaves no room for a face, the head turns to us, as the cat's does.

**An animal rests in the pose that names it, and no two share a body.** The butterfly is seen from above with both pairs of wings spread; the snake from above in a broad S that fills its box, its head lifted and turned and its tongue forked; the hummingbird is small in its box and hovers, wings raised, its needle bill long. The duck is a mallard. The dog has a chest and a tucked belly on short legs, the horse a long neck and long legs with a full mane and tail, the rooster a bird's legs under its sickle tail: each its own body, never one quadruped or one bird recolored. The dog and the wallaby are `amber-dark`, warm as Tooled's are.

**A near limb grows from its body.** No ground shows between a near leg and the body it belongs to: the leg runs up behind the body and overlaps it at its joint, so the animal reads as one, standing or mid-stride. The gap parts an animal's head, its accent and its far limbs from its body where the drawing wants them told apart, and never a near limb from the body it grows from.

**Every figure is drawn ready to rig.** Each part of the contract is its own group with its joint where it turns: the head at the neck, the eyes inside the head, each arm at the shoulder, each forearm at the elbow inside it, each hand at the wrist, each leg at the hip, each shin at the knee inside it, each foot at the ankle. Limbs overlap at a round joint so a turn opens no gap, and a sleeve or a body is drawn over the forearm's round end so a bent arm tucks behind it, as a hand set on a hip does. Parts behind the body are drawn first.

**A member built from people draws them as their own files do, and the gap parts them.** A bust, a crowd or a figure at a desk takes its person's head, hair and garment from that person's file, at a larger size where the head is the subject, and every piece of a person behind is cut by the outline of what stands in front of it grown by the gap, so the gap follows a nod or a bob. A hand alone is one piece in its skin with its crease a darker band, its fingers on gentle curves and never a stack of pills. A hand is caught in the middle of what it does: its measures are taken from a real hand, its thumb bends only as a thumb bends, and no two of its fingers are the same length or stand at the same angle.

**The smaller forms keep the read and drop the detail, and are never a pile of discs.** At 48 px a person is a bust: the hair's own shape over the face, with the hat or the bun where it has one, over a garment's shoulders in its color, parted from the chin by 12 units; at 24 px the same bust parted by 20, its eyes, brows and mouth shed. An animal is its own silhouette cut down, the full drawing less its fussiest pieces, keeping the one feature that names it: the cat's ears, the crow's bill and tail, the rooster's comb and tail, the dog's ear and tail, the duck's bill.

## Plants

**A plant is one body of flat pieces that touch and are told apart by tone.** The gap parts separate things and never one body (rule 2), so a trunk and its crown, a stem and its leaves, a head and its petals touch or overlap with no ground between them; the gap parts a plant only from what stands beside it, a pot, a bird on its perch. Within the body each part is read by its tone against the next: a `graphite` trunk under a `green` crown, `teal` leaves off a `green` stem, `yellow` petals over `amber` ones round a `graphite` center. Every plant stands on one foot line, y = 114 in the 240 box, 6 units above its bottom edge, at rest and in every pose.

**A trunk is one piece widest at its foot**, tapering to the fork and splitting into its limbs, each limb one piece with its twigs, the left climbing into the crown and the right running out under it to a `perch`. A stem is a piece with round ends, or a path that widens where a leaf leaves it.

**A crown is a few lobed pieces, never discs.** A broadleaf crown is three lobed masses that overlap, one behind at the top and two side by side in front, each a scalloped outline of eight to ten shallow lobes; the back one is a second tone, `teal` behind `green`, so the three read as one crown with depth. The line between a crown and a cluster of balls is the depth of the lobe: a lobe cut deep enough to be a half circle is a disc, and a crown of them is a cloud of balls, while a shallow lobe, a quarter of a circle or less, is a clump of leaves. The masses' edges overlap the limbs so nothing floats, and the twigs off each limb sit inside the crown's outline, seen only in `bare`.

**A leaf is one piece with a point**, a lens or a teardrop, its midrib a narrower piece of a second tone laid on it (a `green` rib on a `teal` leaf) where the leaf is large enough to carry one. A petal is one piece repeated in a ring, and two rings of the same petal in two tones are a head.

**One signal color, the bloom or the fruit.** As every Default thing carries one signal (rule 4), a plant's is the part that names it: the tree's three `red` apples, a sunflower's `yellow` petals round its `graphite` center, a bush's berries, a cactus's bloom. The crown and the stem stay in the greens, and a pose that turns the season recolors the masses (`autumn` to `orange`, `amber` and `amber-dark`, `blossom` to `pink` over `paper`) and never adds a second signal.

**A painted bloom is the signal.** A flower, a tulip and a rose take their bloom's paint through a `paint` param, a daisy's `white`, a tulip's `pink` and a rose's `red` by default, and the paint a scene gives is the one signal, the stem and leaves staying `green` with `teal` ribs and the daisy's center its `yellow`. A tulip's back petal and a rose's outer petals are the same paint under a `graphite` veil, so the bloom stays one color told apart by tone. A plant that has no bloom carries its signal in the part that names it: a mushroom's `red` cap with `paper` spots, a potted plant's `orange` pot; grass, a fern, a leaf and a sprout are greens alone.

**A bud and a wilt are poses of the bloom.** `bud` hides the open head and shows a shut one in its place, a daisy's bowed in green sepals, a tulip's a narrow closed cup and a rose's a pointed bud, the leaves held up; `wilt` hangs the head face down from its neck, the stem bent over and the leaves drooped, a tulip's cup parting its front petals and a rose dropping its outer petals to the ground. Both change only opacity, color, tilt and scale, so a scene goes from one to another by `[[go]]`. A leaf's `autumn` turns its blade `orange`, its veins `amber` and folds its tip down.

**A plant is rigged as a body of parts, each jointed low on it** ("Rigging"): the whole plant in its `stem`, jointed at its foot on the foot line, each leaf where it leaves the stem, a `bloom` at its neck, a tree's limbs at the fork and each mass of its crown a part of its own inside the `crown`, so `sway` leans the trunk from its foot, the limbs and the crown a beat behind and each mass later and a little further, the top one last, and the overlap holds at every lean so a crown never tears. `grow` rises from the foot by scale, the stem first and the crown opening over it. A gesture can only dim what it plays on, so a leaf that `shed` drops rests behind the crown's lower edge, drawn before it and hidden by it, and is carried down, faded out near the ground and brought home unseen.

**The smaller forms are the plant's own silhouette cut down, never a pile of discs.** At 48 px a tree is its trunk and fork under one lobed outline, the three masses' outline cut down, with its apples larger; at 24 px a thick trunk under the lobed outline and one apple. A sunflower is its head of fewer petals on its stem, then a round of petals on a stem.

## What Default does not do

- No outlines or strokes, and no light edge.
- No shadows, gradients, glows or blurs.
- No texture and no struck marks.
- No wobble, moving or at rest.
- No more than one signal color to a thing, but a flame.
- No tilted or bent pieces in a still.
- No crown of discs: a crown is lobed pieces, and its lobes are shallow.

## Known gaps in the engine

Each is something the manner wants and the engine does not give. Each is listed here, not worked round.

- **A rect's radius scales only under `lines = "scale"`.** A cast member with no line still has to say `lines = "scale"` for its rounded tiles to shrink with it; without it a small form's radius stays in frame pixels and its pieces come out as round blobs. The radius rides on the line, a key named for something this manner does not have.
- **The `[drawing]` table describes only a line.** Its line, detail, edge, offset and tone mean nothing to a manner with no line, so `default` writes only its `height` and its `wobble` there. A manner whose one stroke is the gap has no row in the table to describe it.
- **A smaller form cannot reuse the full form's parts.** A form's shapes stand in the use with no parts, so a person's bust, which is its full head drawn larger, writes each piece of the head again with its place and size worked out by hand, and a change to the head is made twice. There is no way to say "these shapes of the full form, scaled about this point".
- **A cast member's label is set in the style's one face.** `label = true` draws the name in `[type] font`; a style's `[label]` sets its case, tracking, color and sizes, but not its face. So a cast member's own name cannot be set in Plex Mono, as the sheets set names, without making Mono the face of every title too.
- **Default's roles have no dark-ground pair.** They are laid under every style at their one light-ground value, so on a dark ground a member's `graphite` sinks into the ground. On Default's own ground, a warm taupe of middle value, `graphite` and `paper` both read; on a darker ground than that a member's `graphite` sinks.
- **A role wins over a gradient of the same name.** A style's gradient named `paper`, `steel`, `graphite` or `signal` now paints that role's flat color, since the role is laid under every style and a color is looked up before a gradient.

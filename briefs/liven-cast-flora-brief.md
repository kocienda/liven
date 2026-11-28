# Flora: trees, flowers and other plants in the cast

**Purpose:** The built-in cast has no plant of any kind, and a tree drawn without one comes out as three green discs on a gray bar. Liven needs a set of standard plants, drawn well in all three styles and rigged to do what plants do: sway, grow, bloom and change with the season.

This is the last batch of the cast, after the twelve of `briefs/liven-rigged-cast-brief.md` and the animals of `briefs/liven-cast-animals-brief.md`, and follows the first of those for a member's rules wherever this one does not say otherwise.

---

## Purpose {#purpose}

The user, on 2026-11-26, with a picture of a tree as Liven drew it: "This is the current state of a *tree* as produced by the code. UGH. Pretty awful. Maybe we need a new brief tacked onto the end here for various flora, like trees."

And, with a picture of the sunflower from Tooled's first sheets: "Note that the original designs for the tooled style *had* flowers, like this really lovely sunflower. Got lost along the way I guess. Bring it back!"

---

## Evidence {#evidence}

**[F01] The picture is a tree with nothing of a tree in it.** Three green discs that do not touch, a short gray bar with rounded ends for a trunk, and two gray bars floating beside it, on Tooled's dark hide ground. No part joins another, the crown has no outline of its own, the trunk neither tapers nor forks, and it is drawn with no cut line and no light edge, so it is not in Tooled's manner either. **(verified from the user's picture; which scene and prompt drew it was not read)**

**[F02] No cast member is a plant.** The cast is 76 names in each style (2026-11-27), in the categories `people`, `animals`, `things`, `tech` and `signs`; none is a tree, a flower or a leaf. So a scene that wants a tree has it drawn from nothing. **(verified by listing `Sources/LivenKit/Styles/default/props/` and its `category` lines)**

**[F03] Only Tooled's manner says how a plant is drawn.** `docs/tooled.md`, "People, animals and plants": "a plant is built from one part repeated", a sunflower one ribbed petal in two rings, a pine rows of strokes off a painted trunk, a center painted and then tooled, "a leaf has a rib and barbs", grass "a tuft of three blades fanned from a point, never a lone tick". `docs/default.md` and `docs/neomod.md` say nothing of plants. **(verified by `grep`)**

**[F04] The rig has no kind for a plant.** `CastRigTests.kinds` holds Person, Device, Container, Sign and Animal. **(verified)**

**[F05] A cycle that joins its own start, and a part that holds the rest, are landed.** The birds' arc (`864b7e9`) gave every bird a seamless `fly` and added `body`, the part every other part is in, to the Animal kind. **(verified in `CastRigTests`: `body` leads the Animal list, and the crow's row carries the flying gestures)**

**[F06] A perching bird needs somewhere to perch.** Every bird has a `perch` pose (`briefs/liven-cast-animals-brief.md`, [B05]). A sprite can follow a named part of another through `at('<use>/<part>')` in each frame, which is what a socket is (`briefs/liven-prop-rig-brief.md`, [B02]). **(verified in those briefs; no member offers a perch today)**

**[F07] A pose changes paint and outline.** A `[[go]]` to a `[pose.<name>]` moves a part's place, tilt, scale and opacity, its paint, and a path's `d`, which morphs (`docs/liven.md`). So leaves can turn color, fall away or open without a second member. **(verified)**

**[F08] Tooled's sunflower exists and still draws.** `spikes/drawing-manner/carved/tries/props/sunflower.toml`, 122 lines: twelve painted petals over twelve bare ones, each with a cut rib, a walnut center tooled with rings of struck marks round a bare boss, a leaf-green tube for a stem and two leaves with ribs and barbs, the light edge behind the whole. It was drawn for the sheets the manner was settled on (`tries/animals.liven`, `tries/sheet.liven`) and is the source of the plant rules in `docs/tooled.md` ([F03]). It was never made a cast member: the first cast was 21 names and it was not among them. It passes `liven check` today, and is written before the rig, the 240 px box and Tooled's darker ground. **(verified)**

---

## Decisions {#decisions}

**[B01] Sixteen plants are added, in a new category `plants`.**

| Group | Members |
|---|---|
| Trees and woody things (6) | `tree` (a broadleaf), `pine`, `palm`, `bush`, `cactus`, `seaweed` |
| Flowers (4) | `flower` (a plain daisy that takes its `paint`), `sunflower`, `tulip`, `rose` |
| Small and green (6) | `grass` (a tuft), `fern`, `leaf`, `sprout`, `potted-plant`, `mushroom` |

**[B02] A plant is drawn as it grows, from the ground up.** This is the rule the picture breaks ([F01]). A tree's trunk stands on the ground, is widest at its foot, tapers, and forks into limbs; its crown is one mass with an outline of its own, lobed or layered as its kind is, that overlaps the limbs so nothing floats. A flower is a stem with leaves off it and a head of petals about a center. Every part touches the part it grows from. No plant is a row of discs.

**[B03] Each kind of tree is told apart by its silhouette.** A broadleaf is a round, lobed crown on a forked trunk; a pine is tiers that widen downward on a straight trunk; a palm is a curved trunk with fronds from one point; a cactus is arms off a column. Seen as a black shape in its small form, each must still say which it is, and no two plants share a body recolored.

**[B14] Tooled's `sunflower` is the original, brought back.** The drawing of [F08] becomes the cast member: the same petals, ribs, tooled center, stem and leaves, moved into the 240 px box, rigged, given its small and mark forms and looked at on Tooled's present ground, and changed no further than those need. It is the standard every Tooled plant is held to, and Default's and Neomod's sunflowers are drawn to be as good in their own manners.

**[B04] There is a new kind, Plant, with standard parts.** `stem` (a trunk is a stem), `crown`, `branch`, `leaf`, `bloom`, `fruit` and `root`, numbered where a member has several, and a socket `perch` on a tree's branch ([F04], [F06]). The names join `CastRigTests.kinds` and the reference's table.

**[B05] Every plant sways, and the sway is a seamless cycle.** `sway` is wind: the stem leans a little from its foot, each branch a little more than the limb it is on, the leaves or the head most, each a beat behind the part below, so the motion runs up the plant. It joins its own start, as a gait does ([F05]), and a scene repeats it with `count`. A plant with no sway reads as a sign of a plant.

**[B06] Every plant can grow.** `grow` is a gesture that brings it up from its foot: the stem rising, then the branches, then the leaves and the head opening, in that order. The `sprout` is this at its smallest and is the member a scene uses for something beginning.

**[B07] What a plant does through the year is poses, not members.** A `tree` has `bare`, `autumn` and `blossom` beside its `rest` in leaf; a flower has `bud` and `wilt` beside its open `rest`; a `leaf` has `autumn` ([F07]). So there is no "autumn tree" in the list. A tree may also `shed`, a gesture that drops a few leaves.

**[B08] A tree offers a perch.** Its `perch` socket is on a branch a bird can stand on, so a scene puts a `crow` on a `tree` by following it ([F06]). `Examples/animals.liven`, or an example of this batch's own, shows a bird landing on one.

**[B09] A plant stands at its foot.** Its drawing is in the 240 px box as every member's is, with the foot of its stem at the same height in the box in every style, written in its file, so a scene sets a row of plants on one ground line by one number and `grow` rises from the right place.

**[B10] Each manner gains a section on plants, written from its first tree.** Tooled's rules stand and are added to: one part repeated, marks that follow the growth, a rib and barbs to a leaf ([F03]). Default's and Neomod's are new: in Default, one whole body of flat pieces that touch and are told apart by tone, since its gap parts separate things and never one body (`docs/default.md`, rule 2), a crown as a few lobed pieces and not circles, one signal color, the bloom or the fruit; in Neomod, enamel masses with the hard shadow, the lit part a bloom, a fruit or a lamp-like bud. The assistant is sent the section, so a plant no cast member covers is still drawn as [B02] says.

**[B11] The `sunflower` and the `tree` are drawn first, in all three styles, and shown before anything else.** The sunflower because Tooled's is already approved ([B14]) and gives the other two styles a mark to reach; the tree because it is the plant the user saw fail and the hardest to simplify well. Each as a still at rest and a strip of its `sway`, the tree also in `autumn` and `bare`. The rules of [B10] are written from the approved six.

**[B12] Every plant is drawn in all three styles under one name and one contract**, with full, small and mark forms, the full form rigged and the others at rest, checked on both of its style's grounds. A green plant on Tooled's hide and a dark one on Neomod's slate must both hold.

**[B13] No posted Short's frame moves.** `./check-frames` prints `1149 frames, 0 differ`.

**[B15] The review rounds' lessons hold for a plant.** `briefs/liven-rigged-cast-brief.md`, [B18], written from the user's reviews of the tech, the people and the animals (2026-11-27), governs here as it does every batch. For a plant that means: the feature that names it is written down before it is drawn, and it is named at once at 240 px with no label; it is one idea across the three styles, looked at three across; its small form is its own silhouette cut down, never a pile of discs; it rests as the thing itself at its largest, a `potted-plant` being the one whose pot is part of what it is; calm beats complete, so a crown is not every leaf; and it fits its box at rest, at the far lean of its `sway` and in every pose.

**[B16] What names each of the first seven, written before it is drawn ([B15], [B03]).** Each is judged by this line: shown alone at 240 px with no label, a person names it from the feature, and cannot take it for its neighbor.

| Member | The feature that names it | Not to be taken for |
|---|---|---|
| `sunflower` | A big round head facing us, two rings of long ribbed yellow petals round a broad dark center, on a tall stem with two broad leaves; the head is the largest thing on it and wider than the leaves | a daisy (`flower`), whose head is small and white on a thin stem |
| `tree` | A trunk widest at its foot that forks into two limbs under one round, lobed crown, the crown much wider than the trunk and overlapping the limbs | a `bush`, which has no trunk; a `pine`, whose crown is pointed |
| `pine` | A tall narrow cone of three tiers, each wider than the one above, pointed at its top, on a straight trunk that shows only at the foot | a `tree`, whose crown is round |
| `palm` | A tall thin trunk ringed with bands and curved to one side, a burst of long drooping fronds from one point at its top, a cluster of coconuts under them | a `tree`, whose crown is a mass and whose trunk is straight |
| `bush` | A low mound wider than it is tall, made of clumps of leaves each edged with small pointed leaf tips, its top uneven, on a fan of short stems that meet at the ground with no trunk, a few berries on it (redrawn 2026-11-28: a mound lobed along its top read as a blob) | a `tree`'s crown fallen to the ground: it is lower and wider, and stands on its own base |
| `cactus` | An upright ribbed column with rounded top and two arms that leave it and turn straight up, spines along its ribs and a small flower on its crown | a `tree` (no crown) and a `pine` (no tiers) |
| `seaweed` | Three long wavy ribbons rising from one holdfast on the sea floor, each with blades off it, taller than wide, no head and no crown | `grass`, a short tuft fanned from a point |

**[B17] The contract rows of the seven, one for every style.** A part named in the Plant kind and numbered (`leaf-1`, `branch-2`) is the kind's, since [B04] numbers them where a member has several. `sway` and `grow` are every plant's ([B05], [B06]); no plant of the seven takes a param, the `sunflower` among them.

| Member | Parts | Poses | Gestures | Params |
|---|---|---|---|---|
| `sunflower` | `stem`, `leaf-1`, `leaf-2`, `bloom` (the head: petals and center, jointed where it meets the stem) | `bud` (the head closed and bowed), `wilt` (the head hung, the leaves drooped) | `sway`, `grow` | — |
| `tree` | `stem` (the trunk), `branch-1`, `branch-2` (the limbs it forks into), `crown` (at the fork), `crown-1`, `crown-2`, `crown-3` (its three lobed masses, [B19]), `leaf` (the few that `shed` drops, resting behind the crown's lower edge, [B19]), `perch` (a socket on `branch-2`) | `bare`, `autumn`, `blossom` | `sway`, `grow`, `shed` | — |
| `pine` | `stem`, `crown` (the three tiers), `perch` | — | `sway`, `grow` | — |
| `palm` | `stem`, `crown` (the fronds, jointed at their one point), `fruit` (the coconuts), `perch` | — | `sway`, `grow` | — |
| `bush` | `crown`, `fruit` (the berries) | — | `sway`, `grow` | — |
| `cactus` | `stem` (the column), `branch-1`, `branch-2` (the arms), `bloom` | — | `sway`, `grow` | — |
| `seaweed` | `root` (the holdfast), `stem-1`, `stem-2`, `stem-3` (the ribbons) | — | `sway`, `grow` | — |

How the tree's crown sways, as one part or two or three, was [B11]'s open question; its first drawing settled it, and the row above is amended as [B19] says.

**[B18] A plant's foot stands at y = 114 in the 240 px box**, the box's origin at its center and y down, 6 px above the box's bottom edge so a line's half width and the light edge stay in it. It is the one number for every plant in every style ([B09]): the foot of the stem, or the base of a stemless `bush` or the `seaweed`'s holdfast, rests on it at `rest` and in every pose, and `grow` rises from it.

**[B19] The three open questions, answered on the first tree (2026-11-28).** Drawn in all three styles from one set of lines, the sheet under `spikes/drawing-manner/flora/`.

- **How far a crown simplifies.** In every manner a broadleaf crown is three lobed masses that overlap, one behind at the top and two side by side in front, each a scalloped outline of eight to ten shallow lobes, never a disc and never a cluster of discs: lobes cut deep enough to be half circles read as a cloud of balls, which is the line. In Tooled the masses are all one paint parted by the cut line, each struck with staggered rows of small cups, one under each clump of leaves, the plant's one part repeated; in Default they are flat pieces that touch, the back one a second tone (`teal` behind `green`); in Neomod they are enamel, the back one a deeper green, parted by the hard shadow.
- **What Neomod lights on a tree.** Its fruit: three apples, each a lamp lit red with a small halo, on the dark green it hangs in, and in `blossom` the same three lamps lit pink. Default's signal is the same three apples in `red`, and Tooled hangs three `barn` apples, so the tree is one idea across the three.
- **How a crown sways without tearing.** As three overlapping masses, each its own part (`crown-1`, `crown-2`, `crown-3`) inside the `crown`, jointed low on it: the trunk leans from its foot, the crown from the fork and each mass a beat later and a little further, the top one last and furthest, and the overlap holds at every lean. A morphing `d` was not needed.
- **`shed` and the leaves it drops.** An accent only dims what it plays on, so a leaf clear at rest could never be shown by a gesture. The few leaves `shed` drops rest instead behind the crown's lower edge, drawn before it and hidden by it; `shed` carries each down and away with a flutter, fades it out near the ground and brings it home unseen, its fades laid so it is all but clear on the way back. The row in [B17] is amended to say so.

**[B20] What names each of the last nine, written before it is drawn ([B15], [B03]).** Judged by [B16]'s line: shown alone at 240 px with no label, a person names it from the feature, and cannot take it for its neighbor. The three flowers are told apart by their heads' shapes, never by their paint, since a scene may give all three one color.

| Member | The feature that names it | Not to be taken for |
|---|---|---|
| `flower` | A daisy: one small flat head facing us, a single ring of eight rounded petals round a round center of another tone, on a thin straight stem with two small leaves; the head no wider than the leaves spread, its petals white unless a scene paints them | a `sunflower`, whose head is the largest thing on it, two rings of long pointed petals round a broad dark center, on a tall thick stem |
| `tulip` | A cup seen from the side, taller than wide, of three smooth overlapping petals with pointed tips and a closed rounded base, on a straight stem with two long blade leaves that sheathe it from the foot; no center shows | a `rose`, whose head is round and layered with a spiral at its middle |
| `rose` | A round head seen from a little above, petals wrapped in layers about a spiral at its middle, the outer ones curled back, on a stem with thorns and two toothed leaves off it on short stalks | a `tulip`, a smooth pointed cup with blade leaves from the foot; a `flower`, a flat ring of petals about a center |
| `grass` | A low tuft wider than it is tall, five narrow pointed blades fanned from one point on the foot line, the middle tallest and the outer ones bowed out, no head and no leaflets | `seaweed`, three tall wavy ribbons with blades off them; a `fern`, whose fronds carry leaflets |
| `fern` | Five fronds arching out from one foot, the middle tallest, each a curved rib with paired leaflets off both sides that shorten to its tip, the whole a fan wider than it is tall | `grass`, whose blades are plain; a `palm`'s crown, which is fronds at the top of a trunk |
| `leaf` | One broad leaf standing on a short stalk from the foot, pointed at its tip and widest below its middle, a rib down its length and veins off the rib that follow it toward the tip | a `sprout`, which is two small leaves on a stem from a mound of soil |
| `sprout` | A short curved stem rising from a small mound of soil on the foot line, two round seed leaves opened at its top in a V, the whole smaller than the box and the soil part of it | a `leaf`, one leaf alone with its rib; `grass`, blades with no stem |
| `potted-plant` | A tapered pot with a rim, wider at its mouth, standing on the foot line, soil at its mouth, and three broad leaves on stalks rising from the soil and spreading wider than the pot; the pot is part of what it is and nearly half its height | a `bush`, which stands on the ground on its own stems; a `sprout`, whose soil is a mound and not a pot |
| `mushroom` | A domed cap wider than the stalk is tall, its rim a straight underside with gills, on a short thick pale stalk with a ring below the cap, the cap spotted with round pale spots, the cap its signal or lit part | a `tree`, whose crown is lobed and stands on a trunk that forks; a `bush`, a low mound with no stalk |

**[B21] The contract rows of the last nine, one for every style.** Parts are the Plant kind's ([B04]), numbered as [B17]'s are. `sway` and `grow` are every plant's ([B05], [B06]); each flower has `bud` and `wilt` beside its open `rest` and the `leaf` has `autumn` ([B07]); the `flower`, `tulip` and `rose` take `paint`, the petals' color, as the `heart` does, and no other of the nine takes a param. A thing that never moves on its own is drawn in no part: the `sprout`'s soil and the `potted-plant`'s pot stand still while the plant above them sways, and every foot stands at y = 114 ([B18]). The `potted-plant` stands on the line by its pot, and its `stem` is jointed at the pot's mouth above it, the one plant whose first part is not jointed at the line; the test of the foot line reads it so.

| Member | Parts | Poses | Gestures | Params |
|---|---|---|---|---|
| `flower` | `stem`, `leaf-1`, `leaf-2`, `bloom` (the head: petals and center, jointed where it meets the stem) | `bud` (the head closed and bowed), `wilt` (the head hung, the leaves drooped) | `sway`, `grow` | `paint` (white: a daisy) |
| `tulip` | `stem`, `leaf-1`, `leaf-2` (the blades, jointed at the foot), `bloom` (the cup, jointed at the stem's top) | `bud` (the cup narrow and shut), `wilt` (the cup hung and its petals parted) | `sway`, `grow` | `paint` (pink) |
| `rose` | `stem`, `leaf-1`, `leaf-2`, `bloom` | `bud` (a closed pointed bud), `wilt` (the head hung, the outer petals dropped) | `sway`, `grow` | `paint` (red) |
| `grass` | `leaf-1` to `leaf-5` (the blades, each jointed at the one point) | — | `sway`, `grow` | — |
| `fern` | `leaf-1` to `leaf-5` (the fronds, each jointed at the one foot) | — | `sway`, `grow` | — |
| `leaf` | `stem` (the stalk), `leaf` (the blade, jointed at the stalk's top) | `autumn` (turned to fall's colors, its tip curled a little) | `sway`, `grow` | — |
| `sprout` | `stem`, `leaf-1`, `leaf-2` (the seed leaves, jointed at the stem's top) | — | `sway`, `grow` | — |
| `potted-plant` | `stem` (the plant above the soil, jointed at the pot's mouth), `leaf-1`, `leaf-2`, `leaf-3` | — | `sway`, `grow` (rising from the pot's mouth, the pot standing) | — |
| `mushroom` | `stem` (the stalk), `crown` (the cap, jointed at the stalk's top) | — | `sway`, `grow` | — |

The grass's blades and the fern's fronds are leaves by the kind's names, as a frond is a fern's leaf. Read against the landed seven, no part name falls outside the kind, and no two members share a silhouette: the three flowers share the `sunflower`'s parts but not its outline, each named by its head, and the `grass` and `fern` share their parts with each other but not their blades.

---

## Calls you have not seen {#unseen-calls}

- The sixteen are mine ([B01]); strike, add or swap any. Left out for now: bamboo, willow, vine, wheat, corn, lily pad, cattail, stump and log, and every fruit and vegetable, which are food more than flora.
- `seaweed` is here so the `clownfish` has something to swim past.
- The category is `plants`, one new word in the Cast panel ([B01]).
- A trunk is called `stem` in the rig, so a tree and a flower share a name ([B04]); the alternative is `trunk` for trees alone.
- The `flower` takes its color through `paint`, as the `heart` does; the `tulip` and `rose` take `paint` too, and the `sunflower` does not.
- The work is two arcs, trees then flowers and the small plants ([B11]), not one.

---

## Open Questions {#open-questions}

- **How far a crown can be simplified before it is discs again.** A lobed mass, layered tiers or leaves repeated: each manner will answer differently, and only the first tree in each shows where the line is ([B11]). The user picks by eye.
- **What Neomod lights on a plant.** Its rule is that one part of each thing is lit. A bloom or a fruit can be; a plain tree has neither. Whether a tree's lit part is a blossom, a lamp hung in it or nothing at all is seen on Neomod's tree.
- **Whether a plant's parts can sway apart without tearing.** A crown drawn as one mass cannot lean more at its top than its foot. Either the crown is two or three overlapping masses that each lean, or a path's `d` morphs between two leans. The first tree's strip settles which reads as wind.

---

## Non-goals {#non-goals}

- **Landscapes.** A hill, a ground line, a sky and a cloud bank are a scene's, not a cast member's.
- **Food.** Fruit, vegetables and grain as things to eat are a later batch.
- **Botanical accuracy.** A plant is the two or three parts that say what it is.
- **Procedural growth.** No branching by formula; each plant is drawn.

---

## Exit {#exit}

**Two arcs, in turn**, since both add rows to the contract and the first writes the kind:

- `liven-cast-trees`: each plant's naming feature written down ([B15]); Tooled's `sunflower` brought back ([B14]), then the `sunflower` and the `tree` in all three styles, shown as [B11] says; the Plant kind in `CastRigTests` and `docs/liven.md` ([B04]); each manner's section on plants ([B10]); then `pine`, `palm`, `bush`, `cactus` and `seaweed`, each with its `sway` and `grow` shown as strips, and the tree's `perch` with a bird on it ([B08]).
- `liven-cast-flowers`: `flower`, `tulip`, `rose`, `grass`, `fern`, `leaf`, `sprout`, `potted-plant` and `mushroom`, drawn and rigged in all three styles, each flower's `bud`, open and `wilt` shown.

Each ends with every plant passing `liven check` alone in its three forms in all three styles, the cast's tests green, and `./check-frames` printing `1149 frames, 0 differ`.

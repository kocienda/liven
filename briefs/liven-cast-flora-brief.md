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

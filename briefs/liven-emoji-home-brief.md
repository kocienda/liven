<!-- tug-brief: 4695b871 -->
# Emoji cast: home and clothing

**Purpose:** The built-in cast has four things of a home, landed two days ago, and one thing to wear. The emoji milestone names 69 more: the rest of the house, and a wardrobe of 46 that the people of the cast will later put on.

---

## Purpose {#purpose}

The sixth of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked. It holds the household things and the clothing.

---

## Evidence {#evidence}

**[F01] The topic is 70 members in two emoji subgroups, 69 of them undrawn.** Read from `notes/ccm/registry.tsv` at CCM 0.4: clothing 46, household 24. `bed` is one of the 24 and has landed. **(verified)**

**[F02] `liven-home-cast` landed `bed`, `lamp`, `sofa` and `fireplace` on 2026-11-29**, with `bed` and `sofa` given parts and their legs centered. The registry calls the sofa `couch` and holds a separate m2 member `couch-and-lamp`, which the groundwork of sketch `fce767f1` makes a composition of `sofa` and `lamp`. **(verified by listing the cast and reading the registry)**

**[F03] The cast holds one emoji of clothing, `goggles`.** The fifteen people each wear one garment of their own, named in their contract as a color param: a `hoodie`, a `pullover`, a `coat` (`CastRigTests.human`). **(verified)**

**[F04] The names below are the registry's, and are not settled.** `womans-clothes`, `mans-shoe`, `womans-sandal`, `womans-boot`, `womans-hat`, `rescue-workers-helmet`. The groundwork renames, merges and cuts, and writes `notes/ccm/m2.tsv`. **(verified)**

---

## Decisions {#decisions}

**[B01] The members are this topic's rows of `notes/ccm/m2.tsv`.** The lists in [B04] are the registry's at 0.4 and give way to that file.

**[B02] Each member is drawn in all three styles under one name, by the rules the m1 cast was drawn by**: `briefs/liven-rigged-cast-brief.md` [B03], [B12] as revised, [B16] and [B18]. The batch size is the one the pilot of `briefs/liven-emoji-food-brief.md` [B04] sets.

**[B03] Household things join the four already landed, in their category and to their conventions.** A thing of a room stands on one floor line at its foot, as `bed` and `sofa` do. A thing that opens is a Container or has the pose: `door` has `open`, `elevator` its doors, `window-pane` its `open`, `toilet` its `lid`. A thing with water has a `water` part a scene can turn on: `shower`, `bathtub`.

**[B04] Four batches, one arc each, opened on this brief.**

| Arc | Members |
|---|---|
| `liven-emoji-house` (22) | `door`, `elevator`, `mirror`, `window-pane`, `chair`, `toilet`, `plunger`, `shower`, `bathtub`, `mouse-trap`, `razor`, `lotion-bottle`, `safety-pin`, `broom`, `basket`, `roll-of-paper`, `bucket`, `soap`, `bubbles`, `toothbrush`, `sponge`, `fire-extinguisher` |
| `liven-emoji-garments` (17) | `lab-coat`, `safety-vest`, `necktie`, `t-shirt`, `jeans`, `scarf`, `gloves`, `coat`, `socks`, `dress`, `kimono`, `sari`, `one-piece-swimsuit`, `briefs`, `shorts`, `bikini`, `womans-clothes` |
| `liven-emoji-shoes-and-bags` (14) | `purse`, `handbag`, `clutch-bag`, `shopping-bags`, `backpack`, `thong-sandal`, `mans-shoe`, `running-shoe`, `hiking-boot`, `flat-shoe`, `high-heeled-shoe`, `womans-sandal`, `ballet-shoes`, `womans-boot` |
| `liven-emoji-hats-and-finery` (15) | `glasses`, `sunglasses`, `folding-hand-fan`, `hair-pick`, `crown`, `womans-hat`, `top-hat`, `graduation-cap`, `billed-cap`, `military-helmet`, `rescue-workers-helmet`, `prayer-beads`, `lipstick`, `ring`, `gem` |

The batches run one at a time within this brief.

**[B05] A garment is drawn alone, as it lies or hangs, and is a Sign in a new category, `clothing`.** It is the thing on its own: a `t-shirt` flat with its sleeves out, a `dress` hanging, a shoe side-on on a ground line. Each takes `paint` for its cloth, since a scene will want a red dress as soon as it has a dress.

**[B06] Nothing here is fitted to a person.** A `top-hat` drawn here is a hat on a table. Whether a hat, a pair of glasses or a `lab-coat` can be worn by one of the fifteen people is the question of the spike in `briefs/liven-emoji-people-brief.md`, which decides how a role's outfit is built. If that spike wants a garment's outline to sit on a head or a body, it says what a garment must carry, and the garments drawn here are brought to it then. Drawing them first is right all the same: they are wanted alone, and they give the spike real things to try on.

**[B07] Names that say who wears a thing lose that in the list pass, and the drawing follows the thing.** `womans-boot` is a tall boot, `mans-shoe` a dress shoe, `womans-hat` a wide-brimmed hat. This is said to the groundwork, not decided against it: the names in `m2.tsv` govern.

**[B08] Each batch ends as an m1 batch did.** Every member passes `liven check` alone in each of its forms in all three styles, the cast's tests are green, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether clothing comes before or after the people's spike.** [B06] draws it first. If the user would rather not risk redrawing fifteen hats, `liven-emoji-hats-and-finery` waits for the spike and the other three batches go ahead.

---

## Non-goals {#non-goals}

- **Dressing a person.** That is `briefs/liven-emoji-people-brief.md`.
- **Redrawing `bed`, `lamp`, `sofa` or `fireplace`.**
- **A room.** A scene builds one from these members on a floor line; no member is a furnished room, which is why `couch-and-lamp` is a composition.

---

## Exit {#exit}

**Four arcs, the first `liven-emoji-house`**, each walking a batch as `briefs/liven-emoji-food-brief.md`'s Exit describes.

<!-- tug-brief: 4695b871 -->
# Emoji cast: home and clothing

**Purpose:** The built-in cast has four things of a home, landed two days ago, and one thing to wear. The emoji milestone names 69 more: the rest of the house, and a wardrobe of 46 that the people of the cast will later put on.

---

## Purpose {#purpose}

The sixth of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked. It holds the household things and the clothing.

---

## Evidence {#evidence}

**[F01] The topic is 70 members in two emoji subgroups, 69 of them undrawn.** Read from `notes/ccm/registry.tsv` at CCM 0.4: clothing 46, household 24. `bed` is one of the 24 and has landed. **(verified)** At CCM 0.5, after the naming pass, the topic is 69 members, 68 of them undrawn.

**[F02] `liven-home-cast` landed `bed`, `lamp`, `sofa` and `fireplace` on 2026-11-29**, with `bed` and `sofa` given parts and their legs centered. At CCM 0.5 the registry calls the sofa `sofa`, the cast's name, and the emoji "couch and lamp" is a composition of `sofa` and `lamp`, not a member. **(verified by listing the cast and reading the registry)**

**[F03] The cast holds one emoji of clothing, `goggles`.** The fifteen people each wear one garment of their own, named in their contract as a color param: a `hoodie`, a `pullover`, a `coat` (`CastRigTests.human`). **(verified)**

**[F04] The names below are the registry's at CCM 0.5.** The naming pass of `notes/ccm/renames-0.5.md` gave each member the cast's own word, merged near-duplicates and cut what no scene uses: `womans-clothes` is now `blouse`, `mans-shoe` is now `dress-shoe`, `womans-sandal` is now `sandal`, `womans-boot` is now `boot`, `womans-hat` is now `sun-hat`, `rescue-workers-helmet` is now `rescue-helmet`. **(verified)**

---

## Decisions {#decisions}

**[B01] The members are this topic's m2 rows of `notes/ccm/registry.tsv`.** The lists in [B04] are the registry's at CCM 0.5, after the naming pass of `notes/ccm/renames-0.5.md`; a member the pass merged or cut is not drawn.

**[B02] Each member is drawn in all three styles under one name, by the rules the m1 cast was drawn by**: `briefs/liven-rigged-cast-brief.md` [B03], [B12] as revised, [B16] and [B18]. The batch size is the one the pilot of `briefs/liven-emoji-food-brief.md` [B04] sets.

**[B03] Household things join the four already landed, in their category and to their conventions.** A thing of a room stands on one floor line at its foot, as `bed` and `sofa` do. A thing that opens is a Container or has the pose: `door` has `open`, `elevator` its doors, `window-pane` its `open`, `toilet` its `lid`. A thing with water has a `water` part a scene can turn on: `shower`, `bathtub`.

**[B04] Four batches, one arc each, opened on this brief.**

| Arc | Members |
|---|---|
| `liven-emoji-house` (22) | `door`, `elevator`, `mirror`, `window-pane`, `chair`, `toilet`, `plunger`, `shower`, `bathtub`, `mousetrap`, `razor`, `lotion`, `safety-pin`, `broom`, `basket`, `toilet-paper`, `bucket`, `soap`, `bubbles`, `toothbrush`, `sponge`, `fire-extinguisher` |
| `liven-emoji-garments` (17) | `lab-coat`, `safety-vest`, `necktie`, `t-shirt`, `jeans`, `scarf`, `gloves`, `coat`, `socks`, `dress`, `kimono`, `sari`, `swimsuit`, `briefs`, `shorts`, `bikini`, `blouse` |
| `liven-emoji-shoes-and-bags` (14) | `purse`, `handbag`, `clutch`, `shopping-bag`, `backpack`, `flip-flop`, `dress-shoe`, `sneaker`, `hiking-boot`, `flat-shoe`, `high-heel`, `sandal`, `ballet-shoe`, `boot` |
| `liven-emoji-hats-and-finery` (15) | `glasses`, `sunglasses`, `hand-fan`, `hair-pick`, `crown`, `sun-hat`, `top-hat`, `graduation-cap`, `baseball-cap`, `helmet`, `rescue-helmet`, `prayer-beads`, `lipstick`, `ring`, `gem` |

The batches run one at a time within this brief.

**[B05] A garment is drawn alone, as it lies or hangs, and is a Sign in a new category, `clothing`.** It is the thing on its own: a `t-shirt` flat with its sleeves out, a `dress` hanging, a shoe side-on on a ground line. Each takes `paint` for its cloth, since a scene will want a red dress as soon as it has a dress.

**[B06] Nothing here is fitted to a person.** A `top-hat` drawn here is a hat on a table. Whether a hat, a pair of glasses or a `lab-coat` can be worn by one of the fifteen people is the question of the spike in `briefs/liven-emoji-people-brief.md`, which decides how a role's outfit is built. If that spike wants a garment's outline to sit on a head or a body, it says what a garment must carry, and the garments drawn here are brought to it then. Drawing them first is right all the same: they are wanted alone, and they give the spike real things to try on.

**[B07] Names that say who wears a thing lose that in the list pass, and the drawing follows the thing.** `boot` is a tall boot, `dress-shoe` a dress shoe, `sun-hat` a wide-brimmed hat. This is said to the groundwork, not decided against it: the names in `registry.tsv` govern.

**[B08] Each batch ends as an m1 batch did.** Every member passes `liven check` alone in each of its forms in all three styles, the cast's tests are green, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether clothing comes before or after the people's spike.** [B06] draws it first. If the user would rather not risk redrawing fifteen hats, `liven-emoji-hats-and-finery` waits for the spike and the other three batches go ahead.

---

## Non-goals {#non-goals}

- **Dressing a person.** That is `briefs/liven-emoji-people-brief.md`.
- **Redrawing `bed`, `lamp`, `sofa` or `fireplace`.**
- **A room.** A scene builds one from these members on a floor line; no member is a furnished room, which is why the emoji "couch and lamp" is a composition.

---

## Exit {#exit}

**Four arcs, the first `liven-emoji-house`**, each walking a batch as `briefs/liven-emoji-food-brief.md`'s Exit describes.

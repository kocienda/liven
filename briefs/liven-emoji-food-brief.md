<!-- tug-brief: 44cfd728 -->
# Emoji cast: food and drink

**Purpose:** The built-in cast has one thing to eat or drink, `coffee`. The emoji milestone names 129 more, and its first batch is the pilot that sets how large every later batch of the milestone may be.

---

## Purpose {#purpose}

The user asked for the emoji milestone (m2 of `notes/complete-cast-milestones.md`) to be broken "into manageable pieces... by emoji topic". This is the first of sixteen briefs, the twelve that draw m2's 897 members and the four that carry its variants. It holds food and drink, and it comes first for one reason beyond its size: its first batch, fruit, is the pilot.

---

## Evidence {#evidence}

**[F01] Food and drink is 129 members in seven emoji subgroups.** Read from `notes/ccm/registry.tsv` at CCM 0.4: fruit 19, vegetable 19, prepared 34, Asian 17, sweet 14, drink 19, dishware 7. **(verified)**

**[F02] The cast holds one of them today.** The emoji's "hot beverage" is m1's `coffee`, drawn from above with coffee in its mouth (`liven-cast-coffee`, 2026-11-27). The cast stands at 164 members, the same names in `tooled`, `default` and `neomod`, in six categories, none of them food. **(verified by listing `Sources/LivenKit/Styles/*/props/`)**

**[F03] The names below are the registry's, and are not settled.** They are the emoji's words made lowercase and hyphenated: `fork-and-knife-with-plate`, `teacup-without-handle`, `bottle-with-popping-cork`. The groundwork of sketch `fce767f1` gives each the cast's own word, merges near-duplicates, cuts what no scene uses and writes `notes/ccm/m2.tsv`. **(verified)**

**[F04] m1's batches were ten members and the user's review was the limit.** The 100 members of `briefs/liven-rigged-cast-brief.md` landed in twelve arcs over about two days with about six redraw rounds among them. At ten a batch m2 is about 90 arcs. **(read from `git log`)**

**[F05] One variant lands here.** "Green apple" is `apple` in another color. **(verified in `notes/ccm/xref-m2-emoji.tsv`)**

---

## Decisions {#decisions}

**[B01] The members are this topic's rows of `notes/ccm/m2.tsv`.** The lists in [B05] are the registry's at 0.4 and give way to that file once the groundwork has written it. A member the list pass cut is not drawn; one it renamed is drawn under its new name.

**[B02] Each member is drawn in all three styles under one name, by the rules the m1 cast was drawn by.** They are `briefs/liven-rigged-cast-brief.md` [B03] (each by its manner's text), [B12] as revised (a full form always, a small form only where the full form fails at 48 px), [B16] (the 240 px box and a category) and [B18] (drawn from the feature that names it, and named at once when shown alone at 240 px with no label).

**[B03] Every member here is a Sign in a new category, `food`.** Its parts are the kind's, `mark` above all, with `pulse` and `shake`. A member has a part of its own only where it does something a scene would ask for: `steam` over a hot dish, a `lid`, a `cork`. The category is said here because no existing one fits; the groundwork's category design may rename it.

**[B04] The first batch is the pilot, and what it measures is written back into this brief.** Fruit, 19 members in three styles, is about twice an m1 batch. Its arc records how long the batch took, how many review rounds it needed and how many members were redrawn, and says the batch size the other fifteen briefs should use. If nineteen was too many, the batches in [B05] are cut again before the second is opened.

**[B05] Seven batches, one arc each, opened on this brief.**

| Arc | Members |
|---|---|
| `liven-emoji-fruit` (19), the pilot | `grapes`, `melon`, `watermelon`, `tangerine`, `lemon`, `lime`, `banana`, `pineapple`, `mango`, `apple`, `pear`, `peach`, `cherries`, `strawberry`, `blueberries`, `kiwi-fruit`, `tomato`, `olive`, `coconut` |
| `liven-emoji-vegetables` (19) | `avocado`, `eggplant`, `potato`, `carrot`, `corn`, `hot-pepper`, `bell-pepper`, `cucumber`, `pickle`, `leafy-green`, `broccoli`, `garlic`, `onion`, `peanuts`, `beans`, `chestnut`, `ginger-root`, `pea-pod`, `root-vegetable` |
| `liven-emoji-bakery` (16) | `bread`, `croissant`, `baguette`, `flatbread`, `pretzel`, `bagel`, `pancakes`, `waffle`, `cheese`, `egg`, `frying-pan`, `butter`, `salt`, `bacon`, `popcorn`, `canned-food` |
| `liven-emoji-meals` (18) | `meat-on-bone`, `poultry-leg`, `cut-of-meat`, `hamburger`, `french-fries`, `pizza`, `hot-dog`, `sandwich`, `taco`, `burrito`, `tamale`, `stuffed-flatbread`, `falafel`, `shallow-pan-of-food`, `pot-of-food`, `fondue`, `bowl-with-spoon`, `green-salad` |
| `liven-emoji-asian-food` (17) | `bento-box`, `rice-cracker`, `rice-ball`, `cooked-rice`, `curry-rice`, `steaming-bowl`, `spaghetti`, `roasted-sweet-potato`, `oden`, `sushi`, `fried-shrimp`, `fish-cake-with-swirl`, `moon-cake`, `dango`, `dumpling`, `fortune-cookie`, `takeout-box` |
| `liven-emoji-sweets` (21) | `soft-ice-cream`, `shaved-ice`, `ice-cream`, `doughnut`, `cookie`, `birthday-cake`, `shortcake`, `cupcake`, `pie`, `chocolate-bar`, `candy`, `lollipop`, `custard`, `honey-pot`, and the dishware: `chopsticks`, `fork-and-knife-with-plate`, `fork-and-knife`, `spoon`, `kitchen-knife`, `jar`, `amphora` |
| `liven-emoji-drinks` (19) | `baby-bottle`, `glass-of-milk`, `teapot`, `teacup-without-handle`, `sake`, `bottle-with-popping-cork`, `wine-glass`, `cocktail-glass`, `tropical-drink`, `beer-mug`, `clinking-beer-mugs`, `clinking-glasses`, `tumbler-glass`, `pouring-liquid`, `cup-with-straw`, `bubble-tea`, `beverage-box`, `mate`, `ice` |

The batches run one at a time, in this order.

**[B06] A thing is drawn from the side it is known by.** A fruit or a vegetable stands side-on, whole, with the stem, leaf or cut face that names it: a banana by its curve, a pineapple by its crown, a kiwi by its cut face. A dish is seen from above the table at an angle, so what is in the bowl shows; `coffee`, seen straight down, stays as it is. A batch writes each member's naming feature down before it draws, as [B18] asks.

**[B07] A dish of one culture is drawn from a written description, shown before it is drawn.** `oden`, `dango`, `tamale`, `mate` and their like are easy to draw wrongly from the name alone. The batch writes what each is, in a sentence or two, and the user sees those sentences with the contract rows. No glyph or image of any emoji font is read, as the milestones' "Names only" rule says.

**[B08] A color variant is the member's `paint`.** "Green apple" is `apple` with its paint set, and needs no drawing of its own.

**[B09] Each batch ends as an m1 batch did.** Every member passes `liven check` alone in each of its forms in all three styles, the cast's tests are green, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **The view a dish is drawn from.** [B06] has it at an angle from above. The pilot holds no dish, so the first of `liven-emoji-bakery` shows one in each style for the user to settle.
- **How much of the Asian and festival food a scene needs.** The list pass decides; if it cuts heavily, `liven-emoji-asian-food` folds into `liven-emoji-meals`.

---

## Non-goals {#non-goals}

- **Drawing before the groundwork lands.** `notes/ccm/m2.tsv` and the contract as data come from sketch `fce767f1`; this brief stands on them.
- **Poses for food.** A bitten apple or a half-eaten pizza is a second drawing a member, and no emoji asks for one.
- **The other fifteen briefs' members**, a `fork` at a table setting in a place scene among them.

---

## Exit {#exit}

**Seven arcs, the first `liven-emoji-fruit`.** A batch's first steps: read the three manners' texts and the nearest members already drawn; write each member's naming feature; settle the contract rows and show them; draw the full forms in Tooled, then Default, then Neomod, each shown on a `liven sheet`; then the batch three styles across; then the small forms where one is needed; add each member's contract and category. The pilot's last step is the record [B04] asks for.

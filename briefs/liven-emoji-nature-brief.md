<!-- tug-brief: a9a2ec5c -->
# Emoji cast: plants, sky and land

**Purpose:** The built-in cast has 16 plants and a handful of things of the sky. The emoji milestone names 37 more: weather, the night sky, mountains and coasts, and a few plants. They are what a scene sets its ground and its weather with.

---

## Purpose {#purpose}

The eighth of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked. It holds the weather, the sky, the land and the remaining plants.

---

## Evidence {#evidence}

**[F01] The topic is 40 members in four emoji subgroups.** Read from `notes/ccm/registry.tsv` at CCM 0.4: sky and weather 17, place-geographic 10, plant-other 7, plant-flower 6. **(verified)** At CCM 0.5, after the naming pass, the topic is 37 members.

**[F02] The cast holds the common ones.** Plants: `tree`, `pine`, `palm`, `cactus`, `flower`, `rose`, `sunflower`, `tulip`, `leaf`, `sprout`, `potted-plant`, `mushroom` and four more. Sky: `sun`, `moon`, `cloud`, `star`, `bolt`, `flame`. **(verified in `notes/ccm/xref-m2-emoji.tsv`, the `same` rows)**

**[F03] A plant has a kind of its own.** Kind Plant has `stem`, `crown`, `branch`, `leaf`, `bloom`, `fruit`, `root` and `perch`; each plant stands at its foot on one line in its box with `sway` and `grow` (`Examples/flora.liven`, `Examples/garden.liven`). **(verified)**

**[F04] Twelve compositions and variants are weather on a cloud.** Compositions: "cloud with lightning", "cloud with lightning and rain", "sun behind cloud", "sun behind large cloud", "sun behind small cloud", "sun behind rain cloud". Variants: `cloud` raining and snowing, `umbrella` closed and in rain, `snowman` in falling snow, `sun` with a face. On plants: `flower` white and wilted, `tree` leafless, `leaf` fluttering, `mushroom` brown; and `star` glowing. **(verified)**

**[F05] The names below are the registry's at CCM 0.5.** The naming pass of `notes/ccm/renames-0.5.md` gave each member the cast's own word, merged near-duplicates and cut what no scene uses: `snow-capped-mountain` is a variant of `mountain`, `foggy` is a variant of `bridge`, and the others named here keep theirs. **(verified)**

---

## Decisions {#decisions}

**[B01] The members are this topic's m2 rows of `notes/ccm/registry.tsv`.** The lists in [B04] are the registry's at CCM 0.5, after the naming pass of `notes/ccm/renames-0.5.md`; a member the pass merged or cut is not drawn.

**[B02] Each member is drawn in all three styles under one name, by the rules the m1 cast was drawn by**: `briefs/liven-rigged-cast-brief.md` [B03], [B12] as revised, [B16] and [B18]. The batch size is the one the pilot of `briefs/liven-emoji-food-brief.md` [B04] sets.

**[B03] A plant is a Plant; the sky and the land are Signs in a new category, `nature`.** `sun`, `moon`, `cloud`, `star`, `bolt` and `flame` move to `nature` if the groundwork's categories agree. A thing of the land stands on the ground line the plants stand on, so a `mountain` sits behind a `tree` on one number.

**[B04] Two batches, one arc each, opened on this brief.**

| Arc | Members |
|---|---|
| `liven-emoji-sky` (17) | `thermometer`, `planet`, `shooting-star`, `milky-way`, `tornado`, `fog`, `wind`, `cyclone`, `rainbow`, `umbrella`, `beach-umbrella`, `snowflake`, `snowman`, `comet`, `meteor`, `droplet`, `water-wave` |
| `liven-emoji-land` (20) | `mountain`, `landslide`, `volcano`, `mount-fuji`, `campsite`, `beach`, `desert`, `island`, `park`, `bouquet`, `cherry-blossom`, `lotus`, `rosette`, `hibiscus`, `hyacinth`, `sheaf`, `herb`, `shamrock`, `maple-leaf`, `nest` |

The batches run one at a time within this brief.

**[B05] Weather moves.** A thing of the weather has the one gesture that is the weather: `tornado` turns, `water-wave` rolls, `droplet` falls, `snowflake` drifts, `rainbow` draws itself from one foot to the other, `wind` blows. This is the cast's own rule for `flame`'s `flicker`, and it is what a scene will ask a storm for.

**[B06] `cloud` gains what falls from it, as poses, in `liven-emoji-sky`.** `cloud` gets a part `fall` beneath it and the poses `rain` and `snow`, with a gesture that runs the fall. That covers its two variants and the falling half of three compositions. A cloud with a `bolt` or a `sun` behind it is a composition by the convention of `briefs/liven-emoji-symbols-brief.md` [B06], two members grouped, and nothing is drawn for it. `umbrella` gets the pose `closed`; `snowman` is drawn without snow, since snow is the cloud's.

**[B07] A plant's variants are the poses the cast's plants already have.** `flower` has the pose `wilt` and `tree` the poses `bare`, `autumn` and `blossom` (`Tests/LivenKitTests/CastRigTests.swift`); "wilted flower" and "leafless tree" are those, already drawn. Colors are `paint`. The six new flowers and seven plants are drawn to the Plant kind with `sway`, and `grow` where the plant has a stem.

**[B08] A landscape is drawn as its landform, on the ground line, and is not a framed view.** `mountain`, `volcano`, `desert` and `island` are each the thing itself, wide and low enough to stand behind other members. `campsite`, `beach` and `park` are views; they follow whatever `briefs/liven-emoji-places-brief.md` [B06] settles for a view, and are drawn last in `liven-emoji-land` for that reason.

**[B09] Each batch ends as an m1 batch did.** Every member passes `liven check` alone in each of its forms in all three styles, the cast's tests are green, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether `milky-way` and `fog` can be members at all.** Each is a texture, not a thing with an outline, and each manner forbids gradients or soft edges in its own way. If the list pass keeps them, `liven-emoji-sky` shows one drawing of each before the rest, and they are cut if none reads.

---

## Non-goals {#non-goals}

- **The moon's phases**, which are `briefs/liven-emoji-values-brief.md`.
- **Faces on the sun, the moon and the wind beyond `wind` itself**, which are `briefs/liven-emoji-faces-brief.md`.
- **Particle weather.** Rain over a whole frame is a scene's `each` and `physics`; a member's `fall` is a few drops under one cloud.

---

## Exit {#exit}

**Two arcs, the first `liven-emoji-sky`**, each walking a batch as `briefs/liven-emoji-food-brief.md`'s Exit describes, with an example scene of weather over a ground line at the end of the first.

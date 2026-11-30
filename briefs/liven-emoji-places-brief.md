<!-- tug-brief: 632d48ec -->
# Emoji cast: places

**Purpose:** The built-in cast has three places, `house`, `building` and `globe`. The emoji milestone names 53 more: buildings, landmarks, places of worship and fairground rides. A third of them are pictures of a whole scene, and it has to be decided what a cast member of a scene is.

---

## Purpose {#purpose}

The fifth of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked. It holds the places.

---

## Evidence {#evidence}

**[F01] The topic is 53 members in five emoji subgroups.** Read from `notes/ccm/registry.tsv` at CCM 0.4: place-building 25, place-other 17, place-religious 6, place-map 3, hotel 2. **(verified)**

**[F02] The cast holds `house`, `building` and `globe`**, landed in `liven-cast-places` on 2026-11-28 as Signs. **(verified)**

**[F03] About ten members are a view, not a thing.** `foggy`, `night-with-stars`, `cityscape`, `cityscape-at-dusk`, `sunrise`, `sunrise-over-mountains`, `sunset`, `bridge-at-night` in this topic, and in the land topic `national-park`, `desert-island` and `beach-with-umbrella`. An emoji draws each as a small framed picture. **(read from the names; that they are framed pictures is from knowing the set, not from reading any glyph)**

**[F04] Two members overlap m5.** `world-map` and `map-of-japan` are outlines m5 generates as `map-world` and `map-japan` (`notes/ccm/m5-maps.tsv`). **(verified)**

**[F05] The names below are the registry's, and are not settled.** `japanese-post-office` beside `post-office`, `houses` beside `house`, `wedding`, `love-hotel`. The groundwork of sketch `fce767f1` renames, merges and cuts, and writes `notes/ccm/m2.tsv`. **(verified)**

---

## Decisions {#decisions}

**[B01] The members are this topic's rows of `notes/ccm/m2.tsv`.** The lists in [B04] are the registry's at 0.4 and give way to that file.

**[B02] Each member is drawn in all three styles under one name, by the rules the m1 cast was drawn by**: `briefs/liven-rigged-cast-brief.md` [B03], [B12] as revised, [B16] and [B18]. The batch size is the one the pilot of `briefs/liven-emoji-food-brief.md` [B04] sets.

**[B03] A place is a Sign in a new category, `places`, standing on one ground line at its foot.** `house`, `building` and `globe` move to it if the groundwork's categories agree. A building is drawn front-on, as those two are, so a row of them makes a street on one line, as the plants of `Examples/flora.liven` stand on theirs. Its parts are its own and few: a `door`, a `flag`, a `light` in a window that a scene can turn on.

**[B04] Three batches, one arc each, opened on this brief.**

| Arc | Members |
|---|---|
| `liven-emoji-buildings` (18) | `stadium`, `classical-building`, `building-construction`, `hut`, `houses`, `derelict-house`, `house-with-garden`, `japanese-post-office`, `post-office`, `hospital`, `bank`, `hotel`, `love-hotel`, `convenience-store`, `school`, `department-store`, `factory`, `wedding` |
| `liven-emoji-landmarks` (18) | `japanese-castle`, `castle`, `tokyo-tower`, `statue-of-liberty`, `church`, `mosque`, `hindu-temple`, `synagogue`, `shinto-shrine`, `kaaba`, `brick`, `rock`, `wood`, `world-map`, `map-of-japan`, `compass`, `bellhop-bell`, `luggage` |
| `liven-emoji-fairground` (17) | `fountain`, `tent`, `foggy`, `night-with-stars`, `cityscape`, `sunrise-over-mountains`, `sunrise`, `cityscape-at-dusk`, `sunset`, `bridge-at-night`, `hot-springs`, `carousel-horse`, `playground-slide`, `ferris-wheel`, `roller-coaster`, `barber-pole`, `circus-tent` |

The batches run one at a time within this brief.

**[B05] A building is known by its one sign or shape.** `hospital` by its cross, `bank` by its columns and pediment, `school` by its clock and bell, `factory` by its saw-tooth roof and stack, `post-office` by its letter mark, `hotel` by its sign and rows of windows. Eighteen boxes with windows are the batch's whole risk, so it looks at them side by side at 64 px before it shows them.

**[B06] A view is a card: a small picture in a frame, one member.** The members of [F03] are drawn as a `board` with the view inside it, clipped to the board, in the manner's own colors: the skyline, the sun on the horizon, the bridge. It is how a scene shows "a photo of the city" and it is honest about being a picture. The time of day (`cityscape-at-dusk`, `sunrise`, `sunset`, `night-with-stars`) becomes poses of fewer cards where the list pass merges them. `liven-emoji-fairground` shows one card in each style before it draws the rest.

**[B07] The two maps are left to m5.** `world-map` and `map-of-japan` are recorded as cross-references to `map-world` and `map-japan` and nothing is drawn for them here. `compass` is drawn.

**[B08] A place of worship and a named landmark are drawn from a written description, shown before drawing.** `kaaba`, `shinto-shrine`, `hindu-temple`, `tokyo-tower` and the rest each have a true form. The batch writes what each looks like in a sentence or two and the user sees them with the contract rows; no glyph of any emoji font is read.

**[B09] Each batch ends as an m1 batch did.** Every member passes `liven check` alone in each of its forms in all three styles, the cast's tests are green, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether a view is wanted in the cast at all.** [B06] makes it a card. The other answer is to cut the ten in the list pass, since a scene can build a skyline from `building` and a `sun`. The user settles it on the one card `liven-emoji-fairground` shows first.
- **Whether a ride moves.** A `ferris-wheel` that turns and a `carousel-horse` that rises are each one gesture and are cheap; said here so the batch asks.

---

## Non-goals {#non-goals}

- **Mountains, beaches and deserts**, which are `briefs/liven-emoji-nature-brief.md`.
- **Map outlines**, which are m5.
- **Interiors.** A room is a scene's to build from the home brief's members.

---

## Exit {#exit}

**Three arcs, the first `liven-emoji-buildings`**, each walking a batch as `briefs/liven-emoji-food-brief.md`'s Exit describes, with an example scene of a street on one ground line at the end of the first.

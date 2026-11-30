<!-- tug-brief: 632d48ec -->
# Emoji cast: places

**Purpose:** The built-in cast has three places, `house`, `building` and `globe`. The emoji milestone names 41 more: buildings, landmarks, places of worship and fairground rides. A third of them are pictures of a whole scene, and it has to be decided what a cast member of a scene is.

---

## Purpose {#purpose}

The fifth of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked. It holds the places.

---

## Evidence {#evidence}

**[F01] The topic is 53 members in five emoji subgroups.** Read from `notes/ccm/registry.tsv` at CCM 0.4: place-building 25, place-other 17, place-religious 6, place-map 3, hotel 2. **(verified)** At CCM 0.5, after the naming pass, the topic is 41 members.

**[F02] The cast holds `house`, `building` and `globe`**, landed in `liven-cast-places` on 2026-11-28 as Signs. **(verified)**

**[F03] Seven members are a view, not a thing.** `night-sky`, `cityscape`, `sunrise` and `bridge` in this topic, with the fog, the dusk, the mountains and the sunset their variants since CCM 0.5, and in the land topic `park`, `island` and `beach`. An emoji draws each as a small framed picture. **(read from the names; that they are framed pictures is from knowing the set, not from reading any glyph)**

**[F04] Two members overlapped m5.** `world-map` and `map-of-japan` are outlines m5 generates as `map-world` and `map-japan` (`notes/ccm/m5-maps.tsv`). The naming pass of CCM 0.5 cut `map-of-japan` for it. **(verified)**

**[F05] The names below are the registry's at CCM 0.5.** The naming pass of `notes/ccm/renames-0.5.md` gave each member the cast's own word, merged near-duplicates and cut what no scene uses: `japanese-post-office` is a variant of `post-office`, `houses` is a composition of `house`, `wedding` is now `chapel`, `love-hotel` is a variant of `hotel`, and the others named here keep theirs. **(verified)**

---

## Decisions {#decisions}

**[B01] The members are this topic's m2 rows of `notes/ccm/registry.tsv`.** The lists in [B04] are the registry's at CCM 0.5, after the naming pass of `notes/ccm/renames-0.5.md`; a member the pass merged or cut is not drawn.

**[B02] Each member is drawn in all three styles under one name, by the rules the m1 cast was drawn by**: `briefs/liven-rigged-cast-brief.md` [B03], [B12] as revised, [B16] and [B18]. The batch size is the one the pilot of `briefs/liven-emoji-food-brief.md` [B04] sets.

**[B03] A place is a Sign in a new category, `places`, standing on one ground line at its foot.** `house`, `building` and `globe` move to it if the groundwork's categories agree. A building is drawn front-on, as those two are, so a row of them makes a street on one line, as the plants of `Examples/flora.liven` stand on theirs. Its parts are its own and few: a `door`, a `flag`, a `light` in a window that a scene can turn on.

**[B04] Three batches, one arc each, opened on this brief.**

| Arc | Members |
|---|---|
| `liven-emoji-buildings` (12) | `stadium`, `classical-building`, `hut`, `post-office`, `hospital`, `bank`, `hotel`, `convenience-store`, `school`, `department-store`, `factory`, `chapel` |
| `liven-emoji-landmarks` (16) | `castle`, `tokyo-tower`, `lady-liberty`, `church`, `mosque`, `temple`, `synagogue`, `shrine`, `kaaba`, `brick`, `rock`, `wood`, `world-map`, `compass`, `bellhop-bell`, `luggage` |
| `liven-emoji-fairground` (13) | `fountain`, `tent`, `night-sky`, `cityscape`, `sunrise`, `bridge`, `hot-spring`, `carousel-horse`, `slide`, `ferris-wheel`, `roller-coaster`, `barber-pole`, `circus-tent` |

The batches run one at a time within this brief.

**[B05] A building is known by its one sign or shape.** `hospital` by its cross, `bank` by its columns and pediment, `school` by its clock and bell, `factory` by its saw-tooth roof and stack, `post-office` by its letter mark, `hotel` by its sign and rows of windows. Eighteen boxes with windows are the batch's whole risk, so it looks at them side by side at 64 px before it shows them.

**[B06] A view is a card: a small picture in a frame, one member.** The members of [F03] are drawn as a `board` with the view inside it, clipped to the board, in the manner's own colors: the skyline, the sun on the horizon, the bridge. It is how a scene shows "a photo of the city" and it is honest about being a picture. The time of day is a param of fewer cards since CCM 0.5 merged them: dusk on `cityscape`, sunset and the mountains on `sunrise`, fog on `bridge`, and `night-sky` its own card. `liven-emoji-fairground` shows one card in each style before it draws the rest.

**[B07] The maps are left to m5.** `world-map` is recorded as a cross-reference to `map-world` and nothing is drawn for it here; `map-of-japan` is cut, its emoji `excluded`. `compass` is drawn.

**[B08] A place of worship and a named landmark are drawn from a written description, shown before drawing.** `kaaba`, `shrine`, `temple`, `tokyo-tower` and the rest each have a true form. The batch writes what each looks like in a sentence or two and the user sees them with the contract rows; no glyph of any emoji font is read.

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

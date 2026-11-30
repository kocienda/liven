<!-- tug-brief: e64db1ca -->
# Emoji cast: animals

**Purpose:** The built-in cast has 16 animals, each rigged with a body that moves as the animal does. The emoji milestone names 98 more. They are the costliest plain members of the milestone, since an animal is a gait as well as a drawing.

---

## Purpose {#purpose}

The seventh of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked. It holds the animals.

---

## Evidence {#evidence}

**[F01] The topic is 100 members in five emoji subgroups.** Read from `notes/ccm/registry.tsv` at CCM 0.4: mammal 49, bird 16, marine 16, bug 14, reptile 5. **(verified)** At CCM 0.5, after the naming pass, the topic is 98 members.

**[F02] The cast's 16 animals share one kind and a contract a body plan.** Kind Animal has `body`, `head`, `eyes`, `lids`, `mouth`, `ears`, `tail`, wings, a `fin`, and legs with shins, two or four. A quadruped (`cat`, `horse`) has four legs each bending at its shin, the pose `alert`, the gestures `blink`, `nod` and `walk`, and a `stride`. A bird that flies (`crow`) has the poses `perch` and `flight` and the gestures `flap`, `walk`, `sing`, `fly`, `take-off` and `land`. A small form is the silhouette cut down. **(verified in `Tests/LivenKitTests/CastRigTests.swift` and `briefs/liven-cast-animals-brief.md`)**

**[F03] The animals took more arcs a member than anything else in m1.** Twelve animals landed in `liven-cast-birds`, `liven-cast-beasts` and their review rounds, eight in one arc at the most, with "a real gait" given to every animal in the second. **(read from `git log`)**

**[F04] The user found Neomod's animals weak.** From `notes/notes.md`: organic shapes, "basically all the animals", did not capture the jauntiness and quirkiness of the people. `liven-neomod-language` and `liven-neomod-finish` rewrote Neomod's rules and redrew 58 members after that note. **(verified; whether the redrawn animals now satisfy the user is not known)**

**[F05] Seven members are not animals.** `pawprint`, `feather`, `wing`, `spider-web`, `shell`, `coral` and `microbe` are things. **(read from the names)**

**[F06] Nine variants are a head alone.** `cow`, `monkey`, `mouse-animal`, `pig`, `tiger`, `dragon` and, in the cast, `dog`, `horse`, `rabbit` and `cat` each have an emoji that is the face only. Others: `camel` with two humps, `whale` spouting, `chick` facing us, `dog` in a harness and in a vest, `butterfly` as a monarch. **(verified in `notes/ccm/xref-m2-emoji.tsv`)**

**[F07] The names below are the registry's at CCM 0.5.** The naming pass of `notes/ccm/renames-0.5.md` gave each member the cast's own word, merged near-duplicates and cut what no scene uses: `water-buffalo` is now `buffalo`, and the others named here keep theirs. **(verified)**

---

## Decisions {#decisions}

**[B01] The members are this topic's m2 rows of `notes/ccm/registry.tsv`.** The lists in [B05] are the registry's at CCM 0.5, after the naming pass of `notes/ccm/renames-0.5.md`; a member the pass merged or cut is not drawn.

**[B02] Each member is drawn in all three styles under one name, by the rules the m1 cast was drawn by**: `briefs/liven-rigged-cast-brief.md` [B03], [B12] as revised, [B16] and [B18], and `briefs/liven-cast-animals-brief.md` for what an animal is.

**[B03] Every animal is rigged to the body plan of the nearest animal in the cast, and no animal is a still.** A four-legged mammal takes `horse`'s or `cat`'s contract whole, with its own `stride`. A bird that flies takes `crow`'s; one that does not (`penguin`, `chicken`, `turkey`, `dodo`) takes `duck`'s walk. A fish takes `clownfish`'s, a `fin` and a `swim`. A snake-like or legless one takes `snake`'s. An insect has `body`, `head`, wings where it has them, and one gesture, `crawl` or `flap`; its legs do not bend. A new body plan (the `kangaroo`'s hop, the `octopus`'s arms, the `crab`'s sideways walk, the `bat`'s hanging rest) is written as a contract row and shown before its batch draws.

**[B04] The batches are about twelve, not twenty.** The pilot of `briefs/liven-emoji-food-brief.md` measures Signs. An animal is its drawing, its rig and its gait in three styles, and [F03] says eight was a full arc. If the pilot's batch size comes out under twenty, these shrink by the same share.

**[B05] Seven batches, one arc each, opened on this brief.**

| Arc | Members |
|---|---|
| `liven-emoji-farm` (11) | `cow`, `ox`, `buffalo`, `pig`, `boar`, `ram`, `ewe`, `goat`, `donkey`, `llama`, `camel` |
| `liven-emoji-savanna` (12) | `lion`, `tiger`, `leopard`, `giraffe`, `elephant`, `mammoth`, `rhinoceros`, `hippopotamus`, `zebra`, `deer`, `moose`, `bison` |
| `liven-emoji-forest` (12) | `monkey`, `gorilla`, `orangutan`, `wolf`, `fox`, `raccoon`, `bear`, `polar-bear`, `panda`, `koala`, `sloth`, `kangaroo` |
| `liven-emoji-small-mammals` (13) | `poodle`, `unicorn`, `mouse-animal`, `rat`, `hamster`, `chipmunk`, `beaver`, `hedgehog`, `bat`, `otter`, `skunk`, `badger`, `pawprint` |
| `liven-emoji-more-birds` (15) | `turkey`, `chicken`, `chick`, `bird`, `penguin`, `dove`, `eagle`, `swan`, `dodo`, `feather`, `peacock`, `parrot`, `wing`, `goose`, `phoenix` |
| `liven-emoji-sea` (16) | `whale`, `dolphin`, `orca`, `seal`, `fish`, `blowfish`, `shark`, `octopus`, `shell`, `coral`, `jellyfish`, `crab`, `lobster`, `shrimp`, `squid`, `oyster` |
| `liven-emoji-bugs-and-reptiles` (19) | `snail`, `caterpillar`, `ant`, `bee`, `ladybug`, `cricket`, `cockroach`, `spider`, `spider-web`, `scorpion`, `mosquito`, `fly`, `worm`, `microbe`, `crocodile`, `lizard`, `dragon`, `sauropod`, `t-rex` |

`liven-emoji-farm` comes first: its members are the nearest to `horse`, so it tests the rule of [B03] where it is easiest. The batches run one at a time within this brief.

**[B06] Each animal rests in the pose that names it, and is its own body.** This is the cast's rule already: a `sloth` hangs, a `flamingo` stands on one leg, a `giraffe` is its neck. Twelve four-legged mammals drawn to one template with a different head are the failure to avoid, and a batch looks at its silhouettes alone, filled black, before any detail is drawn.

**[B07] The things of [F05] are Signs in `animals`.** `feather`, `pawprint`, `spider-web` and the rest take `pulse` and `shake` and no body.

**[B08] A head alone is the member's small form where it needs one, and is otherwise not drawn.** The cast's rule gives a member a small form only where the full form fails at 48 px, and for a person that form is a bust. An animal whose full form fails small takes its head as its small form, which serves the emoji's "face" at the size an emoji is used. A member whose silhouette holds at 48 px gets no head. `camel` gets the pose `two-humps`, `whale` the gesture `spout`; the dog's harness and vest and the monarch's markings are left as recorded variants with nothing drawn.

**[B09] Each batch ends as an m1 batch did, with the gait shown.** Every member passes `liven check` alone in each of its forms in all three styles, the cast's tests are green, `./check-frames` prints `1149 frames, 0 differ`, and each walking member is shown on a strip carried at its stride.

---

## Open Questions {#open-questions}

- **Whether Neomod's animals are now good enough to make 98 more of.** [F04]. Before `liven-emoji-farm` draws, the user looks at a sheet of Neomod's 16 animals as they stand. If they are still weak, a round on Neomod's rule for animals comes first, on those 16, and this brief waits for it.
- **How far the mythic and the extinct are wanted.** `unicorn`, `dragon`, `phoenix`, `dodo`, `mammoth`, `sauropod`, `t-rex`. The list pass decides; they are drawn as the rest are if kept.

---

## Non-goals {#non-goals}

- **A second gait a member.** A `horse` gallops; a new mammal walks, and gets a second gait only if a scene asks.
- **The expressions of `cat`**, which are `briefs/liven-emoji-faces-brief.md`.
- **Redrawing the 16 in the cast**, beyond what the first open question may bring.

---

## Exit {#exit}

**Seven arcs, the first `liven-emoji-farm`**, after the sheet of the first open question. A batch's first steps: read `briefs/liven-cast-animals-brief.md` and the nearest animals as drawn; write each member's naming feature and its body plan; show the contract rows and the black silhouettes; draw the full forms a style at a time on a `liven sheet`; rig and time the gait; then the small forms.

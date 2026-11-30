<!-- tug-brief: 140aefe3 -->
# Emoji cast: people

**Purpose:** The built-in cast has fifteen people, each a person and nothing more. The emoji milestone names 93 members that are a person as something: in a job, at a sport, in a costume, doing a thing. How such a member is built from the fifteen is not decided, and it must be before 93 of them are drawn three times.

---

## Purpose {#purpose}

The eleventh of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked. Unlike the ten before it, it cannot start with a batch: it starts with a spike, a trial sheet that settles how a role is built.

---

## Evidence {#evidence}

**[F01] The topic is 93 members.** Read from `notes/ccm/registry.tsv` at CCM 0.4: person-role 29, person-sport 17, person-fantasy 13, person-activity 10, person-symbol 5, person-resting 3, family 3, person 1 (`baby`), and the twelve creature faces set here because they are characters: face-costume 7, monkey-face 3, face-negative 2. **(verified)**

**[F02] The fifteen people share one contract.** Each is kind Person with the parts `head`, `eyes`, two arms each of `arm`, `forearm` and `hand`, and two legs each of `leg`, `shin` and `foot`; the poses `wave` and `hips`; the gestures `blink`, `nod`, `wave` and `walk`; and two params, `skin` and the color of its one garment (`CastRigTests.human`). They are five men, five women and five drawn as neither, the same person in all three manners. A small form of each is a bust. **(verified in `Tests/LivenKitTests/CastRigTests.swift` and `CLAUDE.md`)**

**[F03] A rig has slots and sockets.** A prop's `[slot.<name>]` is a group a scene fills, and a part may be a socket a scene hangs another member on: `Examples/rig.liven` has a kid with a lolly at its hand's socket. A prop cannot use another prop. **(the first two verified in `CLAUDE.md`; the third is my reading and the spike confirms it)**

**[F04] Nearly every member here has two variants, "as a man" and "as a woman".** About 120 variant rows: each role, sport, fantasy character and activity twice, and some a third time "facing right". `wheelchair-user` has twelve. **(verified in `notes/ccm/xref-m2-emoji.tsv`)**

**[F05] A small form rests, and a person's small form is a bust.** A member drawn under 80 px shows no pose. A `firefighter` at emoji size is then a head in a helmet, and a `surfing` at that size has no board. **(verified in `CLAUDE.md`: "a use drawn in a smaller form rests")**

**[F06] The milestones document leaves one rule open.** "Decisions for you", 1: emoji roles and sports were made members and SF Symbols' 86 `figure.*` activities poses of `adult`, and "one rule should cover both". **(verified)**

**[F07] The user called the cast's people its best work in Neomod**: "the general shape, proportions, and the smirk are good" (`notes/notes.md`). **(verified)**

---

## Decisions {#decisions}

**[B01] The members are this topic's rows of `notes/ccm/m2.tsv`.** The lists in [B06] are the registry's at 0.4 and give way to that file.

**[B02] A spike comes first and draws nothing that ships.** It takes three roles, `firefighter`, `cook` and `astronaut`, one sport, `surfing`, and one costume, `vampire`, and draws each two ways in all three styles on sheets under `spikes/`:

1. **A member of its own**: one person's whole body redrawn in the role's clothes, holding the role's thing, rigged to the people's contract.
2. **An outfit worn**: the role's hat, clothes and thing drawn as pieces that sit on the head, body and hand of any of the fifteen.

It shows each at 240 px and at 48 px, and the user chooses. The second way is cheaper by far if it holds, since 29 roles become 29 outfits on fifteen people. It may need the engine: [F03] says a prop cannot use a prop today.

**[B03] Until the spike says otherwise, a role is a member of its own, drawn once, as neither a man nor a woman.** This is the default the batches of [B06] are sized for. It follows `adult`, `kid` and `elder`, and it keeps every role's name a thing a scene can cast today. "As a man" and "as a woman" are then recorded variants with nothing drawn; a scene that wants a particular firefighter gets one when the second way of [B02] exists.

**[B04] Every member is rigged to the people's contract, whole.** A `firefighter` waves and walks as `adult` does, with the same parts, so a scene's gos and plays carry from one person to another. What a role adds is its own words: a `hat`, the thing in its hand at the hand's socket, and one gesture that is the job, `spray`, `stir`, `salute`.

**[B05] A sport or an activity is a person resting in the pose that names it, with its gear.** `surfing` rests on a board, crouched; `swimming` rests mid-stroke; `person-in-lotus-position` sits. It has one gesture, the motion repeated: a stroke, a pedal turn, a juggle. This is the rule [F06] asks for, said for m2: **a thing a person does with gear or in a place is a member; a thing a person does with the body alone is a pose of a person** and is `briefs/liven-emoji-postures-brief.md`'s. m4's `figure.*` are sorted by the same rule when m4 is scoped.

**[B06] Five batches after the spike, one arc each, opened on this brief.**

| Arc | Members |
|---|---|
| `liven-emoji-roles-one` (15) | `health-worker`, `student`, `teacher`, `judge`, `farmer`, `cook`, `mechanic`, `factory-worker`, `office-worker`, `scientist`, `technologist`, `singer`, `artist`, `pilot`, `astronaut` |
| `liven-emoji-roles-two` (15) | `firefighter`, `police-officer`, `detective`, `guard`, `ninja`, `construction-worker`, `person-with-crown`, `person-wearing-turban`, `person-with-skullcap`, `person-in-tuxedo`, `person-with-veil`, `pregnant-person`, `feeding-baby`, `person-with-headscarf`, `baby` |
| `liven-emoji-athletes` (17) | `fencing`, `horse-racing`, `skier`, `snowboarder`, `golfing`, `surfing`, `rowing-boat`, `swimming`, `bouncing-ball`, `lifting-weights`, `biking`, `mountain-biking`, `cartwheeling`, `wrestling`, `playing-water-polo`, `playing-handball`, `juggling` |
| `liven-emoji-characters` (25) | `baby-angel`, `santa-claus`, `superhero`, `supervillain`, `mage`, `fairy`, `vampire`, `merperson`, `elf`, `genie`, `zombie`, `troll`, `hairy-creature`, `pile-of-poo`, `clown-face`, `ogre`, `goblin`, `ghost`, `alien`, `alien-monster`, `skull`, `skull-and-crossbones`, `see-no-evil-monkey`, `hear-no-evil-monkey`, `speak-no-evil-monkey` |
| `liven-emoji-doing` (21) | `getting-massage`, `getting-haircut`, `person-with-white-cane`, `wheelchair-user`, `ballet-dancer`, `person-in-suit-levitating`, `person-with-bunny-ears`, `person-in-steamy-room`, `climbing`, `dancer`, `person-in-lotus-position`, `taking-bath`, `person-in-bed`, `holding-hands`, `kiss`, `couple-with-heart`, `speaking-head`, `hugging`, `family`, `footprints`, `fingerprint` |

A person rigged whole costs more than a Sign, so these are held near fifteen whatever the pilot of `briefs/liven-emoji-food-brief.md` finds. `liven-emoji-characters` is 25 because twelve of it are heads.

**[B07] The creature faces are members with heads of their own, to `face`'s contract.** `ghost`, `alien`, `ogre`, `skull` and the rest are Person with `head` and `eyes`, `blink` and `nod`, as `face` and `robot` are. The three monkeys are one drawing three times, the hands over eyes, ears and mouth.

**[B08] Every member takes `skin`, and a small form that keeps the role.** The small form is a bust with the hat or the collar that names the role; where a member is named by what it holds or rides (`surfing`, `rowing-boat`), its small form is the whole figure simplified, not a bust, since a bust would lose the thing. Each manner's "Sizes" says so.

**[B09] Each batch ends as an m1 batch did.** Every member passes `liven check` alone in each of its forms in all three styles, the cast's tests are green, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Which way a role is built**, which is the spike's whole question, [B02]. If the user chooses the outfit, this brief is rewritten: its roles become outfits, its batches change, and an engine change for a prop that wears another may come first.
- **Whether "as a man" and "as a woman" are ever drawn.** [B03] leaves them undrawn under the first way. Under the second they are free.
- **The members two people make.** `holding-hands`, `kiss`, `couple-with-heart`, `hugging`, `wrestling` and `family` hold two or more bodies. `crowd` is three people in one member with two of them as parts; the same is assumed here, and the families' 29 variants are `briefs/liven-emoji-postures-brief.md`'s.

---

## Non-goals {#non-goals}

- **Postures of a person alone**: walking, running, kneeling, shrugging. They are `briefs/liven-emoji-postures-brief.md`.
- **Expressions.** A role's face is the cast's resting face; expressions are `briefs/liven-emoji-faces-brief.md`.
- **Changing the fifteen.** Their drawings, proportions and contract stand.
- **Clothing as things**, which is `briefs/liven-emoji-home-brief.md`.

---

## Exit {#exit}

**A design spike, then five arcs.** The spike is its own arc, `liven-emoji-people-spike`: the five subjects of [B02] drawn both ways in three styles on sheets, at 240 and 48 px, with a note of what the second way would need of the engine, and nothing added to the cast. The user chooses on the sheets, this brief is brought up to date with the choice in the same turn, and `liven-emoji-roles-one` opens on it.

<!-- tug-brief: e444b719 -->
# Emoji cast: postures and families

**Purpose:** The people of the built-in cast can wave, put their hands on their hips and walk. The emoji set names fourteen more things a person does with the body alone, six kinds of hair, and 38 groupings of people into families and couples. All are variants of members, and this brief says how each is carried.

---

## Purpose {#purpose}

The fourteenth of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked, and the second of the four that carry variants. It draws no new member.

---

## Evidence {#evidence}

**[F01] 57 emoji names are variants of `adult`, and they are fourteen postures and six kinds of hair.** Read from `notes/ccm/xref-m2-emoji.tsv`. The postures: `walking`, `running`, `standing`, `kneeling` (the four the file calls poses), and bowing, facepalming, frowning, pouting, gesturing NO, gesturing OK, raising a hand, shrugging, tipping a hand, and the sign for deaf (the ten it calls gestures). Each appears as a person, a man and a woman, and the first four again "facing right". The hair: bald, beard, blond, curly, red, white, which also appear six times each on `gent` and `gal`. **(verified)**

**[F02] The fifteen people share one contract**: the poses `wave` and `hips` and the gestures `blink`, `nod`, `wave` and `walk`, on arms that bend at shoulder, elbow and wrist and legs that bend at hip, knee and ankle (`CastRigTests.human`, `CastRigTests.person`). `walk` is already there. **(verified)**

**[F03] A rig's pose is a table of where parts stand, and a gesture is accents on parts.** A pose is taken by a go; a gesture returns to rest (`briefs/liven-rigged-cast-brief.md`, Exit). Neither needs a new drawing where the parts already bend. **(verified in `CLAUDE.md`'s account of `Rig.swift`)**

**[F04] A person's small form is a bust and rests.** Under 80 px a person shows no pose, and a bust has no legs to kneel on. **(verified)**

**[F05] 29 emoji names are variants of `family`, and 9 more of `kiss`, `couple-with-heart` and `holding-hands`.** A family's detail is a list of who is in it: "adult, adult, child", "man, woman, girl, boy", "woman, woman, boy, boy". The couples are "man, man", "woman, man", "woman, woman". **(verified)**

**[F06] `crowd` is three people in one member**, a head and eyes in front and two more as the parts `back-left` and `back-right`. **(verified in `Tests/LivenKitTests/CastRigTests.swift`)**

---

## Decisions {#decisions}

**[B01] This brief waits on `briefs/liven-emoji-people-brief.md`.** That brief's spike settles how a role's outfit sits on a person and may change the people's contract. Postures are added to the contract after it, once, so they are not written twice.

**[B02] The fourteen postures are added to the people's shared contract, so all fifteen people take them.** A posture is a pose or a gesture over parts every person already has, so it is a table of angles a person, not a drawing. The emoji name three people for each; giving them to all fifteen is the same work fifteen times over in numbers, and it keeps the rule that a go written for one person works on another. The rows are written in `CastRigTests.human`, so a person who lacks one fails the cast's tests.

**[B03] Which are poses and which are gestures follows what the body does, not the emoji's list.**

| Posture | Is a | Why |
|---|---|---|
| `stand` | the rest | every person already rests standing |
| `kneel`, `bow`, `shrug`, `facepalm` | pose | a place the body goes to and can stay |
| `run` | gesture, with a stride | a cycle that carries the person, as `walk` is |
| `no` (arms crossed), `ok` (arms overhead), `raise-hand`, `tip-hand`, `deaf` | pose | a held sign |
| `frown`, `pout` | left to the faces | the body does nothing; they are expressions |

So the contract gains nine poses and one gesture. `frown` and `pout` are recorded as cross-references to `briefs/liven-emoji-faces-brief.md`, where they are drawn if the people take expressions.

**[B04] `run` is a real gait, timed and carried.** It gets a `stride` as `walk` has, so a person runs across a frame without sliding, and is shown on a strip. It is the one costly item here: fifteen people, three styles, one cycle each, by the method `liven-cast-beasts` used for the animals' gaits.

**[B05] "Facing right" is a flipped `scale`, and "as a man" or "as a woman" is the person the scene casts.** Neither is a variant to draw. A scene that wants a woman running casts `gal` and plays `run`. The 21 "facing right" rows and the man and woman rows of every posture are recorded as satisfied by that.

**[B06] Hair is not added.** The fifteen people are fifteen particular people with their own hair, the same in all three manners by the identity table of `briefs/liven-rigged-cast-brief.md`. Blond, red and white hair would be a `hair` color param on each, which is cheap and could be added; bald, curly and a beard are other heads. The eighteen hair rows stay recorded variants with nothing drawn. If the user wants hair color, it is one param on fifteen people and is said in the open questions.

**[B07] A family is a member built as `crowd` is, and its 29 variants are not drawn.** `family` (a member of the people brief) is drawn once: two adults and a child, as heads and shoulders. Who is in a family, by count and by who each is, is a value that picks a drawing, the second of the engine gaps the groundwork of sketch `fce767f1` specifies. Until a member can take such a value, a scene that wants a particular family groups the people it wants. The couples' nine variants are the same and are left the same way.

**[B08] The postures are shown full, and the small form is untouched.** A person under 80 px is a bust; a bust that kneels means nothing. The poses that show above the shoulders, `raise-hand`, `ok`, `facepalm` and `shrug`, are the only ones a bust could carry, and they wait on the same engine addition the faces wait on.

**[B09] The work ends with the contract and the frames held.** Every person takes every posture in all three styles, each shown on a `liven sheet` and `run` on a strip, the cast's tests are green, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether a `hair` color param is wanted on the fifteen**, [B06].
- **Whether the roles take the postures too.** If a role is a member of its own, rigged to the people's contract whole (`briefs/liven-emoji-people-brief.md` [B04]), then 29 roles and 13 characters each need the nine poses and `run`. If a role is an outfit worn, they come free. This is one more weight on that brief's spike, and should be said to the user when the spike is shown.
- **Whether SF Symbols' 86 `figure.*` activities belong here.** By `briefs/liven-emoji-people-brief.md` [B05] those done with the body alone are poses of a person. They are m4's and are sorted when m4 is scoped; nothing here draws them.

---

## Non-goals {#non-goals}

- **New people.** No member is added.
- **Sports and jobs**, which are members in `briefs/liven-emoji-people-brief.md`.
- **Expressions of the face**, which are `briefs/liven-emoji-faces-brief.md`.

---

## Exit {#exit}

**Two arcs, after the people brief's spike has been decided.** `liven-emoji-postures` adds the nine poses of [B03] to all fifteen people in three styles and to the contract. `liven-emoji-run` adds the gait of [B04] and an example scene of a person running across a frame.

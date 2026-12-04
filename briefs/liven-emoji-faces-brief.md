<!-- tug-brief: 48b9adfc -->
# Emoji cast: faces

**Superseded in part.** The brief `liven-face-expressions` supersedes this brief's order and its first open question: the people of the cast come first, each wearing a face set its style draws once, and the 110 names are reduced in `notes/ccm/face-expressions.md` before anything is drawn. This brief's arcs for the extras and for the other faces, the cat, the sun and the moon, stand, and follow that one.

**Purpose:** The emoji set's best-known part is its 110 faces. The user decided they are expressions of the cast's one `face` and not 110 members. Today `face` has no mouth and no brows, and an expression would not show at the size a face is used. This brief says what has to be true before the faces are drawn, and how the 110 reduce.

---

## Purpose {#purpose}

The thirteenth of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked, and the first of the four that carry variants. It draws no new member.

---

## Evidence {#evidence}

**[F01] 110 emoji names are variants of `face`.** By emoji subgroup, read from `notes/ccm/xref-m2-emoji.tsv`: concerned 27, neutral and skeptical 16, smiling 15, unwell 12, affection 9, hand 7, tongue 6, sleepy 6, negative 6, hat 3, glasses 3. Each row's detail is the emoji's name and nothing more: "expression: anxious face with sweat". **(verified)**

**[F02] The user decided it on 2026-11-27.** `notes/complete-cast-milestones.md`, "Decided", 1: "Faces are expressions of the one `face`. The 110 stay variants in the registry. If a small form still cannot take a pose when m2's faces are drawn, they become members then, and that is recorded as a correction." **(verified)**

**[F03] `face` today is a head and eyes.** Its contract: kind Person, parts `head` and `eyes`, gestures `blink` and `nod`, a `paint` param, no poses. The Person kind's standard parts include `brows`, `lids` and `mouth`, which `face` does not have. **(verified in `Tests/LivenKitTests/CastRigTests.swift`)**

**[F04] A small form cannot take a pose.** A use drawn under its form's height rests, and its gos and plays are noted and not shown. An emoji face is used at text size. **(verified in `CLAUDE.md`: "a use drawn in a smaller form rests, its gos and plays noted in `Scene.rigNotes`")**

**[F05] Nine of the cat's eleven variants are the same expressions on a cat's head**, and the sun, the moon and the wind have faces among their variants. **(verified)**

**[F06] The user's note on Neomod's face**, from `notes/notes.md`: among the "very weak" round shapes, and rotated without reason. `liven-neomod-redraws` and `liven-neomod-language` redrew it after. **(verified; how it stands with the user now is not known)**

---

## Decisions {#decisions}

**[B01] The faces wait on one engine addition: a small form that takes a pose.** It is the first of the three gaps the groundwork of sketch `fce767f1` specifies. No expression is drawn until it has landed, since [F04] would make every one of them the resting face at the size faces are used. If the user would rather not wait, the correction [F02] already allows is taken instead and this brief is rewritten for 110 members.

**[B02] The 110 are reduced to a table of parts before anything is drawn.** An expression is a choice for each of a few parts: the `eyes` (open, closed, smiling, wide, hearts, stars, spirals, crosses, rolled), the `brows` (rest, raised, knit, sad), the `mouth` (smile, grin, open, flat, frown, wavy, zipped, tongue out, kiss), and an extra (a tear, sweat, a flush, a halo, horns, a bandage, a mask, a thermometer, a hat, glasses, a hand). The first step of the first arc writes that table: one row an emoji name, one column a part, each cell a named state. The table is reviewed by the user before a part is drawn. I expect about forty part states in all; the table says the true number.

**[B03] A part state is drawn once, and an expression is a pose that names its states.** `face` gains the parts `brows`, `lids` and `mouth` and a part for each extra, in all three styles. Each state of a part is drawn once, as a shape the pose shows or a place the pose moves the part to. A pose, `joy` or `worried` or `sleepy`, is then a few lines that say which states it uses, and costs no drawing. The 110 are 110 poses over about forty drawings a style, not 110 drawings a style.

**[B04] A pose is named for the feeling, in the cast's own word.** "Beaming face with smiling eyes" is not a pose name. The table of [B02] gives each a short word, `beam`, `wink`, `sob`, `smirk`, and the emoji's name stays in the `xref` row as the cross-reference. Two emoji that reduce to the same states are one pose, recorded as such.

**[B05] The small form carries the same parts, simplified.** At 48 px a face holds eyes and a mouth and one extra, and no brows. Each part state has a small drawing where the full one fails, and the small form's pose uses those. This is what [B01]'s engine work is for, and the engine brief is written to this need: a form says which of its parts a pose moves.

**[B06] The expressions move from one to another.** A go from `rest` to `joy` moves the mouth and the brows; it does not swap a picture. That is what a pose gives over a member, and it is the reason the user's decision is worth its wait. Where a state is another shape (hearts for eyes), the go fades the one out and the other in.

**[B07] Three batches by what they add, one arc each, opened on this brief.**

| Arc | What it adds | Emoji subgroups it covers |
|---|---|---|
| `liven-emoji-face-parts` | The table of [B02]; `brows`, `lids` and `mouth` on `face` in three styles; the states of eyes, brows and mouth; the poses they alone make | smiling 15, neutral and skeptical 16, most of concerned 27, tongue 6, negative 6 |
| `liven-emoji-face-extras` | The extras: tears, sweat, flush, hearts, zzz, steam, the unwell ones' props, hats, glasses, hands | affection 9, sleepy 6, unwell 12, hand 7, hat 3, glasses 3, the rest of concerned |
| `liven-emoji-other-faces` | The same poses on `cat`'s head, and a face for `sun`, `moon` and the wind where the list keeps them | the cat's 9, and four of the moon's |

**[B08] The cat's expressions reuse the table, not the drawings.** A cat's mouth is not a person's. `cat` gains the same part names on its head and the nine poses the emoji name, drawn for a cat, and shows them in its head-alone small form (`briefs/liven-emoji-animals-brief.md` [B08]).

**[B09] Each arc ends with the contract and the frames held.** `face`'s contract row gains its parts and poses in all three styles, every pose is shown on a `liven sheet` at 240 and 48 px, the cast's tests are green, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether the fifteen people take the expressions too.** A person's head has `head` and `eyes` as `face` does. If `face`'s parts and poses are written so a person can carry them, every person can smile and frown, which a scene with people wants far more than a lone yellow face. It would triple the drawing of the mouth and brows at least, since people's heads differ. I would do `face` first and decide on the sheet.
- **Whether Neomod's `face` is right as it stands**, [F06]. Its parts are drawn on it, so if it is to be redrawn that comes before the first arc.
- **How many poses the user wants of the 110.** The table will show near-duplicates ("grinning face", "grinning face with big eyes", "grinning face with smiling eyes"). Cutting to about sixty distinct feelings is my guess at the right size; the user decides on the table.

---

## Non-goals {#non-goals}

- **110 members.** Refused by the user on 2026-11-27, with the one way back that [F02] records.
- **The creature faces.** `ghost`, `alien`, `clown` and the rest are members, in `briefs/liven-emoji-people-brief.md`.
- **Lip sync.** A mouth that opens with the narration's words is a different feature with the same parts; it is not here.

---

## Exit {#exit}

**Three arcs, the first `liven-emoji-face-parts`**, opened once a small form takes a pose. Its first step is the table of [B02], shown to the user before any part is drawn.

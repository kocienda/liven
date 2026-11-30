<!-- tug-brief: 62f4fdda -->
# Emoji cast: hands and body

**Purpose:** The built-in cast has three hands, each redrawn twice before it was right, and the user still finds Neomod's weak. The emoji milestone names 26 more hands and 13 parts of the body. Twenty-six hands drawn one at a time will not agree with one another; they need one hand they are all made from.

---

## Purpose {#purpose}

The twelfth of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked. Like the people, it starts with a spike.

---

## Evidence {#evidence}

**[F01] The topic is 44 members.** Read from `notes/ccm/registry.tsv` at CCM 0.4: hand-fingers-partial 9, hand-fingers-open 7, hands 7, hand-prop 3, hand-fingers-closed 2, hand-single-finger 1, and body-parts 15. **(verified)** At CCM 0.5, after the naming pass, the topic is 39 members.

**[F02] The cast's three hands are single outlines.** `waving-hand`, `thumbs-up` and `pointing-hand` are each a Sign with one part, `mark`, a `skin` param, and one gesture of its own (`wave`, `click`); `thumbs-up` has the pose `down`. **(verified in `Tests/LivenKitTests/CastRigTests.swift`)**

**[F03] They took three arcs to get there.** `liven-cast-people` added them; `liven-cast-hands` redrew all three "as single outlines" and then redrew two "from real hand measures", all on 2026-11-28. **(read from `git log`)**

**[F04] The user's judgment of Neomod's hands**, from `notes/notes.md`: "Hand shapes: very weak. No life. Awkward. No jauntiness at all." `liven-neomod-language` and `liven-neomod-finish` rewrote Neomod's rules after that note. **(verified; whether the hands as they stand now satisfy the user is not known)**

**[F05] Hands are used small.** An emoji hand is read at text size, and a member under 80 px is drawn in its small form, which rests: it shows no pose. **(verified in `CLAUDE.md`)**

**[F06] Variants that land here.** `fist` oncoming and facing right, `palm-hand` palm up, `pushing-hand` and `side-hand` facing right, `pointing-hand` from the back in four directions and at the viewer, `thumbs-up` turned left, right and down. **(verified in `notes/ccm/xref-m2-emoji.tsv`)**

**[F07] The names below are the registry's at CCM 0.5.** The naming pass of `notes/ccm/renames-0.5.md` gave each member the cast's own word, merged near-duplicates and cut what no scene uses: `hand-with-index-finger-and-thumb-crossed` is now `finger-heart`, `raised-back-of-hand` is a variant of `raised-hand`, `hand-with-fingers-splayed` is a variant of `raised-hand`. **(verified)**

---

## Decisions {#decisions}

**[B01] The members are this topic's m2 rows of `notes/ccm/registry.tsv`.** The lists in [B05] are the registry's at CCM 0.5, after the naming pass of `notes/ccm/renames-0.5.md`; a member the pass merged or cut is not drawn.

**[B02] A spike comes first, and what it makes is one hand a manner.** It writes down the hand's measures once, from the real measures `liven-cast-hands` used: the palm's width and height, each finger's length and width, the thumb's root and reach, the wrist. It then draws that one hand in each style in six gestures chosen to span the set: open palm, fist, `victory-hand`, `ok-hand`, `pinching-hand` and `folded-hands`. The six are shown together on a sheet a style, at 240 px and at 48 px. The user judges two things: whether the six are plainly one hand, and whether each style's hand has the life the people have.

**[B03] Each gesture is a member of its own, a single outline, built from the spike's hand.** A hand is not one rigged member with 26 poses. [F05] is the reason: a hand is used small, a small form shows no pose, and so a pose would show an open palm for every gesture at the size hands are used. A member a gesture also keeps every name a thing a scene casts. What makes them one hand is the measures of [B02], held in each manner's text, not a shared rig.

**[B04] The spike's measures and rules go into each manner's text.** `docs/tooled.md`, `docs/default.md` and `docs/neomod.md` each gain a section on the hand: its measures, how a finger bends, how fingers that touch are told apart in that manner (a cut line, a tone, a shadow), and how its skin is taken. The three hands in the cast are brought to it in the first batch, redrawn only if they disagree with the sheet.

**[B05] Three batches after the spike, one arc each, opened on this brief.**

| Arc | Members |
|---|---|
| `liven-emoji-one-hand` (16) | `raised-hand`, `vulcan-salute`, `side-hand`, `palm-hand`, `pushing-hand`, `fist`, `middle-finger`, `ok-hand`, `pinched-fingers`, `pinching-hand`, `victory-hand`, `crossed-fingers`, `finger-heart`, `love-you-hand`, `horns-hand`, `shaka` |
| `liven-emoji-two-hands` (10) | `clapping-hands`, `raising-hands`, `heart-hands`, `open-hands`, `cupped-hands`, `handshake`, `folded-hands`, `writing-hand`, `nail-polish`, `selfie` |
| `liven-emoji-body` (13) | `biceps`, `prosthetic-arm`, `prosthetic-leg`, `leg`, `foot`, `ear`, `nose`, `anatomical-heart`, `lungs`, `tooth`, `bone`, `tongue`, `mouth` |

**[B06] Every hand and body part is a Sign in `people` that takes `skin`**, as the three in the cast do, with one gesture where the hand's meaning is a motion: `clapping-hands` claps, `handshake` shakes, `shaka` rocks. A pair of hands is one member with the two as parts, `hand-left` and `hand-right`.

**[B07] A direction is the scene's to turn, and a view from the back is not drawn.** "Facing right" is a flipped `scale`. `thumbs-up` already has `down`. The back-of-hand `pointing-hand` and the hands "at the viewer" are second drawings of a member for a view a scene rarely needs; they stay recorded variants with nothing drawn.

**[B08] A part of the body is drawn as the thing, plainly, and from the side that names it.** An `ear` and a `nose` in profile, a `tooth` with its roots, `lungs` as the pair, `anatomical-heart` unlike `heart`. They are for a scene that explains a body, so each is drawn true.

**[B09] Each batch ends as an m1 batch did.** Every member passes `liven check` alone in each of its forms in all three styles, the cast's tests are green, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether one rigged hand is wanted as well.** [B03] says members. A rigged hand whose fingers curl would let a scene count on its fingers or close a fist in motion at large sizes. It is a different thing from the 26 and could be one more member, `hand`, drawn after them. The spike's sheet is where to ask.
- **Whether `middle-finger` is wanted.** The list pass decides; the user's call.

---

## Non-goals {#non-goals}

- **The hands of the fifteen people.** A person's `hand-left` is a mitt at the end of an arm and stays one.
- **Skin tones as members.** `skin` is the param; the emoji's 2,040 skin-tone sequences were left out of the milestone at the start.
- **Sign language.** The set holds a few handshapes and no grammar of them.

---

## Exit {#exit}

**A design spike, then three arcs.** The spike is its own arc, `liven-emoji-hands-spike`: the measures, the six gestures of [B02] in three styles on sheets under `spikes/`, and the draft of each manner's section on the hand. The user chooses on the sheets, this brief is brought up to date in the same turn, and `liven-emoji-one-hand` opens on it.

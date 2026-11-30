<!-- tug-brief: fa45c316 -->
# Emoji cast: values and text

**Purpose:** About 160 emoji names are a member of the cast with one thing set: a clock at a time, a moon at a phase, a button with a word on it, a key with a character, a heart in a color, an arrow pointing some way. Some of these the cast can already do, some need a param it lacks, and some need the engine. This brief sorts them and says what is built.

---

## Purpose {#purpose}

The fifteenth of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked, and the third of the four that carry variants. It draws no new member.

---

## Evidence {#evidence}

**[F01] The variants, by the member they land on.** Read from `notes/ccm/xref-m2-emoji.tsv`:

| Member | Variants | What varies |
|---|---|---|
| `button` | 41 | the word or character on it |
| `clock` | 24 | the time, each hour and half hour |
| `heart` | 23 | 12 colors, 2 gestures, a pair, a pair turning, on a tile, as a card suit, and the five the naming pass of CCM 0.5 merged in: with an arrow, with a ribbon, on fire, broken and mending |
| `square` | 15 | 9 colors, and black and white each in four sizes |
| `arrow` | 14 | 8 directions, two with two heads, and five with a word (BACK, END, ON!, SOON, TOP) |
| `keycap` | 13 | the character: 0 to 10, # and * |
| `moon` | 13 | 9 phases, and 4 with a face |
| `circle` | 11 | 9 colors, a ring, a ring round a dot |
| `globe` | 4 | which side of the world shows, and one with meridians |
| `banknote` | 4 | the currency, and one with wings |
| `diamond`, `triangle` | 7 | color, size and direction, and a diamond with a dot at its center, merged in at CCM 0.5 |

**(verified)**

**[F02] What the members are today.** `button` is a Sign with `board` and `content`, a slot `face`, the gesture `press` and a param `stand_in`. `clock` has the parts `board`, `hour` and `minute` and no poses. `heart` and `arrow` each have one `mark` and a `paint`. `moon` has one `mark`, no params, and the gesture `rock`. **(verified in `Tests/LivenKitTests/CastRigTests.swift`)**

**[F03] The milestones document names three engine needs behind these.** "A value that picks a drawing": a clock's time, a moon's phase and a battery's level are "a param that chooses among drawn states. Today that is a pose a sprite goes to". "Text in a member": `keycap` and the lettered buttons take a character; "`button` already carries a word; the rule for how a member sets text in each manner is not written". The groundwork of sketch `fce767f1` specifies both. **(verified)**

**[F04] A prop's params fill `$name` in its shapes, and a `=` value is worked out by Bingo.** `Filler` fills every `$name` of a prop, and a param's value can sit in a formula. Whether a prop's param can set a part's tilt in a rig, so `clock` could turn its hands from a `time`, I have not checked. **(the first sentence verified in `CLAUDE.md`; the second not verified, and checking it is the first step)**

**[F05] A sprite already has `size`, `tilt`, a two-number `scale` and, on these members, `paint`.** **(verified)**

---

## Decisions {#decisions}

**[B01] Each variant is sorted into one of four ways it is carried, and only two of them are work.**

| Way | What it means | Which variants |
|---|---|---|
| The scene's own | A sprite's `paint`, `size`, `tilt` or flipped `scale` already does it | every color of `heart`, `square`, `circle`, `diamond`; every size; the 8 directions of `arrow`; `triangle` up and down |
| A pose | A state drawn once on the member | `circle`'s `ring` and its ring round a dot; `arrow`'s two heads; `heart`'s pair; `globe` with meridians; `banknote` with wings |
| A value | A param that picks or computes the drawing | `clock`'s time; `moon`'s phase; `globe`'s side; `banknote`'s currency |
| Text | A character or a word set in the member | `button`'s 41, `keycap`'s 13, `arrow`'s five words |

About 50 of the 160 are the scene's own and are recorded as satisfied, with a line in `docs/liven.md` saying so for each member. The poses are drawn here. The values and the text are the work.

**[B02] `clock` takes a `time`, and its hands are worked out, not posed.** One param, written as `"10:10"`, turns `hour` and `minute` to their angles by a formula. Twenty-four poses would be the wrong shape: a scene wants a quarter past, and wants the hands to run. If [F04] holds, this needs nothing of the engine and is done first, as the proof of a computed value. If it does not, what it needs is said to the engine's brief. The clock rests at 10:10, as the cast's dials do.

**[B03] `moon` takes a `phase`, a number from 0 to 1, and draws its lit part by it.** New is 0, full is 0.5. The lit part is the moon's disc cut by a second outline that the phase moves, an `op` of two outlines, so every phase between the eight named ones is drawn as well and a scene can run a month. The eight names are words the param also takes. This is a computed value, as the clock's is, and not a choice among eight drawings.

**[B04] `globe`'s side and `banknote`'s currency wait for a value that picks a drawing.** Each is a choice among a few drawings with nothing between them. They are drawn when the engine addition lands, as three poses of `globe`'s land and four marks on `banknote`, and are small.

**[B05] Text in a member is one rule a manner, written before any is set.** A member that carries a word names the face, the case, the tracking and the color it is set in, and how it is fitted to its board, in its manner's text: `docs/tooled.md`, `docs/default.md` and `docs/neomod.md` each gain the rule, read with what `button` does today. The rule reuses `Style.Label`, the style's own setting for a member's name, where that fits. A character too wide for its board is scaled to fit and never clipped.

**[B06] `button` and `keycap` take a `text` param, and the 54 emoji are 54 values of it.** No lettered button is drawn. "COOL", "FREE", "NEW", "SOS" and the blood types are words a scene writes; `keycap` shows one or two characters. The Japanese lettered buttons are text in a script the built-in faces may not hold: whether IBM Plex has the characters is checked, and if not, those rows stay recorded with nothing set, since the cast does not carry a font for them.

**[B07] `arrow`'s five words are an `arrow` and a text, grouped by the scene.** "BACK" under a left arrow is a composition by the convention of `briefs/liven-emoji-symbols-brief.md` [B06], and no param.

**[B08] `heart`'s two gestures are added to it.** `beat` and `grow` join `pulse` and `shake` in all three styles. "As a card suit" follows what `briefs/liven-emoji-sport-brief.md` decides for the four suits.

**[B09] The work ends with the contract and the frames held.** Each changed member's contract row gains its params, poses and gestures in all three styles, each value is shown on a `liven sheet` across its range, the cast's tests are green, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether a rig can take a computed value today**, [F04]. Settled by reading `Props.expand` and trying `clock`; it decides whether [B02] and [B03] wait on the engine.
- **Whether `battery`'s level and `speaker`'s volume should be values too.** They are poses today or about to be. A battery that drains by a number is the same idea as the clock, and a scene would use it. Not asked by any emoji; said so it can be added while the idea is in hand.
- **How the moon's faces are carried.** Four of its variants have a face. They follow `briefs/liven-emoji-faces-brief.md` [B07], which draws them if the list keeps them.

---

## Non-goals {#non-goals}

- **SF Symbols' 1,109 characters in a circle or square.** They are m4's `character-badge`; the text rule of [B05] is written so it will serve them, and nothing here draws them.
- **A font for every script.** Text in a member is set in the faces Liven has.
- **Flags**, the largest value of all, which are `briefs/liven-emoji-flags-brief.md`.

---

## Exit {#exit}

**Three arcs.** `liven-emoji-clock-and-moon` checks [F04], gives `clock` its `time` and `moon` its `phase`, draws the poses of [B01] and adds `heart`'s gestures; it needs the engine only if the check fails. `liven-emoji-member-text` writes the rule of [B05] into the three manners and gives `button` and `keycap` their `text`; it opens after `liven-emoji-shapes` of the symbols brief has drawn `keycap`. `liven-emoji-picked-values` draws `globe`'s sides and `banknote`'s currencies once a value can pick a drawing.

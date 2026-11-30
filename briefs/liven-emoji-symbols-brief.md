<!-- tug-brief: 658fab7f -->
# Emoji cast: symbols and signs

**Purpose:** The emoji milestone names 107 symbols the built-in cast lacks: signage, warnings, playback marks, math, the zodiac, the marks of faiths, shapes, and the small marks of feeling. This brief draws them, and settles the one convention by which two members are put together.

---

## Purpose {#purpose}

The third of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked. Symbols are the flattest drawings of the milestone and the ones most used small, and they carry two things the other briefs lean on: the shapes that take a color or a character, and the compositions.

---

## Evidence {#evidence}

**[F01] The topic is 107 members in sixteen emoji subgroups.** Read from `notes/ccm/registry.tsv` at CCM 0.4: other-symbol 16, religion 13, zodiac 13, transport-sign 12, av-symbol 12, emotion 10, warning 6, heart 6, math 5, geometric 4, gender 3, arrow 2, currency 2, punctuation 1, keycap 1, flag 1. **(verified)**

**[F02] The cast's category `signs` holds 20 today**, among them `arrow`, `plus`, `question`, `warning`, `check`, `cross`, `star`, `heart`, `flag`, `play`. Each is a Sign with one `mark`, `pulse` and `shake`, and several take `paint`. **(verified in `Tests/LivenKitTests/CastRigTests.swift`)**

**[F03] The names below are the registry's, and are not settled.** `japanese-symbol-for-beginner`, `part-alternation-mark` and `eight-spoked-asterisk` are the source's words. The groundwork of sketch `fce767f1` renames, merges and cuts, and writes `notes/ccm/m2.tsv`. **(verified)**

**[F04] Six members here are hosts.** `square` (15 variants), `circle` (11), `keycap` (13), `diamond` (4), `triangle` (2) and `exclamation` (2) are named by no single emoji, or by one, and carry the rest as a color, a size or a character. **(verified in `notes/ccm/xref-m2-emoji.tsv`)**

**[F05] The milestone has 22 compositions, and most name a member of this topic.** Six are a thing "under `prohibited`" (no bicycles, no smoking, no mobile phones, no pedestrians, no littering, non-potable water). The rest are two members side by side, crossed, or one on another: "exclamation question mark", "play or pause button", "heart exclamation", "sparkling heart", "love letter", "eye in speech bubble", "hammer and pick", "locked with key", "cloud with lightning", "sun behind cloud". **(verified)**

**[F06] Small variants that land here.** `turn-arrow` mirrored and curving up or down, `refresh` counterclockwise, `fast-forward` in three other directions, `next-track` reversed, `repeat` once, `brightness` bright, `curly-loop` doubled, `exclamation` doubled and in white, and on members in the cast: `check` in a box and on a tile, `cross` on a tile, `question` in white, `play` in three other directions. **(verified)**

---

## Decisions {#decisions}

**[B01] The members are this topic's rows of `notes/ccm/m2.tsv`.** The lists in [B04] are the registry's at 0.4 and give way to that file.

**[B02] Each member is drawn in all three styles under one name, by the rules the m1 cast was drawn by**: `briefs/liven-rigged-cast-brief.md` [B03], [B12] as revised, [B16] and [B18]. The batch size is the one the pilot of `briefs/liven-emoji-food-brief.md` [B04] sets.

**[B03] Every member is a Sign in `signs`, with one `mark` and a `paint` where its color is its own to choose.** A sign that is a plate with a mark on it (the transport signs, the lettered symbols) has a `board` and a `mark`, as `button` has.

**[B04] Six batches, one arc each, opened on this brief.**

| Arc | Members |
|---|---|
| `liven-emoji-signage` (18) | `atm-sign`, `litter-in-bin-sign`, `potable-water`, `mens-room`, `womens-room`, `restroom`, `baby-symbol`, `water-closet`, `passport-control`, `customs`, `baggage-claim`, `left-luggage`, `children-crossing`, `no-entry`, `prohibited`, `no-one-under-eighteen`, `radioactive`, `biohazard` |
| `liven-emoji-marks` (22) | `shuffle`, `repeat`, `fast-forward`, `next-track`, `pause`, `stop`, `record`, `eject`, `cinema`, `brightness`, `antenna-bars`, `wireless`, `multiply`, `minus`, `divide`, `equals`, `infinity`, `turn-arrow`, `refresh`, `currency-exchange`, `dollar`, `wavy-dash` |
| `liven-emoji-zodiac` (16) | `aries`, `taurus`, `gemini`, `cancer`, `leo`, `virgo`, `libra`, `scorpio`, `sagittarius`, `capricorn`, `aquarius`, `pisces`, `ophiuchus`, `female-sign`, `male-sign`, `transgender-symbol` |
| `liven-emoji-emblems` (19) | `place-of-worship`, `atom-symbol`, `om`, `star-of-david`, `wheel-of-dharma`, `yin-yang`, `latin-cross`, `orthodox-cross`, `star-and-crescent`, `peace-symbol`, `menorah`, `dotted-six-pointed-star`, `khanda`, `medical-symbol`, `recycling-symbol`, `fleur-de-lis`, `trident-emblem`, `name-badge`, `japanese-symbol-for-beginner` |
| `liven-emoji-shapes` (15) | `square`, `circle`, `diamond`, `triangle`, `diamond-with-a-dot`, `keycap`, `curly-loop`, `part-alternation-mark`, `eight-spoked-asterisk`, `eight-pointed-star`, `sparkle-sign`, `copyright`, `registered`, `trade-mark`, `splatter` |
| `liven-emoji-feelings` (17) | `kiss-mark`, `hundred`, `anger-symbol`, `fight-cloud`, `collision`, `dizzy`, `sweat-droplets`, `dashing-away`, `hole`, `zzz`, `heart-with-arrow`, `heart-with-ribbon`, `exclamation`, `broken-heart`, `heart-on-fire`, `mending-heart`, `chequered-flag` |

`liven-emoji-signage` comes first, since it draws `prohibited`, which [B06] needs. The batches run one at a time within this brief.

**[B05] A symbol with a fixed design keeps its design.** A zodiac sign, the mark of a faith, the biohazard and radioactive marks and the recycling symbol each have a true form. A manner gives it material, the cut line, the flat piece, the enamel and shadow, and never redraws its geometry. Each is drawn from a written description of its construction, shown with the contract rows, and no font's glyph is read.

**[B06] A composition is two members named together, drawn by one of four words, and is no member.** The four are `under` (the first beneath a second, as a thing under `prohibited`), `beside`, `crossed` and `on` (the second small at the first's corner or in its slot). `liven-emoji-signage` writes the convention into `docs/liven.md` as something a scene does with two sprites and a group, with the sizes and offsets each word means, and draws the six prohibitions as its check. It adds no engine feature: if a composition cannot be said by a group of two sprites, the batch says so and it goes to the open questions. The other briefs' compositions use the same four words.

**[B07] The hosts are drawn once, with what a variant needs already in them.** `square`, `circle`, `diamond` and `triangle` take `paint`, and a size is a sprite's `size`, so their 32 color and size variants need no drawing. `circle` has a pose `ring`. `keycap` is drawn as a key with a `face` slot; the character on it is `briefs/liven-emoji-values-brief.md`'s. `copyright`, `registered`, `trade-mark` and `hundred` hold fixed letters, drawn as outlines.

**[B08] A direction is a tilt or a flip, and a small state is a pose.** The variants of [F06] that are a symbol turned are left to the scene. `repeat` gets a pose `once`, `brightness` a pose `bright`, `check` and `cross` nothing: a mark on a tile is a composition by [B06].

**[B09] Each batch ends as an m1 batch did.** Every member passes `liven check` alone in each of its forms in all three styles, the cast's tests are green, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether a composition should become one thing a sprite says.** [B06] keeps it a scene's group. `notes/complete-cast-milestones.md` lists "a frame and a badge" as an engine need, with m3 and m4's 1,195 compositions behind it; m2's 22 do not justify it alone. Settle it when m3 is scoped.
- **Which marks of faiths and which obscure marks the list pass keeps.** The user's call; the batches shrink to what is kept.

---

## Non-goals {#non-goals}

- **The characters on a `keycap` and the words on an `arrow` or a `button`**, which are `briefs/liven-emoji-values-brief.md`.
- **The 18 colors and gestures of `heart`**, in the same brief.
- **Country flags**, which are `briefs/liven-emoji-flags-brief.md`; `chequered-flag` is a member here because it is no country's.
- **Lucide's and SF Symbols' interface marks**, cut in CCM 0.2.

---

## Exit {#exit}

**Six arcs, the first `liven-emoji-signage`**, each walking a batch as `briefs/liven-emoji-food-brief.md`'s Exit describes. The first arc also writes [B06]'s convention and proves it on the six prohibitions.

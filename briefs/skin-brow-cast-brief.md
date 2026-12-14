<!-- tug-brief: 290d0886 -->
# The brow, forehead and temple's skin, on every person and creature

**Purpose:** B2's brow sheet failed: bone and muscle show through it, the five creatures draw slabs, it reads as a cap, and Jobs is not fitted. It is to be rebuilt so it covers what is under it on every casting, with its border at the hairline and the forehead's muscle strips mended.

---

## Purpose {#purpose}

The user, on B2's close: "VERY DISAPPOINTING... It is simply unacceptable that you give up and show me images that you know do not pass." Their three answers:

- "Fix the creatures. Come up with a comprehensive plan for this skin that covers all the people and creatures."
- "The strips themselves should be mended. We'll need to try to control the change in looks as long as we do not change the behaviors of the muscles."
- "I want the best possible results to judge before we move on. So yes, move the border to the hairline."

They also asked why the skin looks like "a very thin sheet" and not flesh.

The findings on why the sheet fails, and the engine key that answers them, are `briefs/skin-sheet-cast-brief.md`. This brief is the cast's side.

---

## Evidence {#evidence}

**[F01] What stands in the tree.** `reels/props/skull.toml` holds B2's sheet behind `brow_skin` (default 0): the mesh `brow-skin`, its params, the eye's still skin stood out at its outer edge while the brow draws (`bwob` in `psout`), the lines as toned art, and the strips narrowed to 0.4 under the skin (`bwfw`). `./check-looks` is unchanged with the params at default. `Scripts/make-brow-sheets.sh` draws the three sheets. **(verified)**

**[F02] What of it held.** The lap of brow over eye is seamless from the front, from below and in profile. Level rings whose hidden stretch runs through the head make a sound patch with free edges. Tones smoothed over 10 mm hide the grid's shear beside the outer bar. The lines draw where addressed. The load is 789 ms cold against 570 for the eyes alone. **(verified, by eye and `liven timing --load`)**

**[F03] The forehead strips are flat and 50 mm wide.** `frontalis-i-$n` and `frontalis-e-$n` are lofts with rings up to `[0.14 * U * frontalis_w, 0.014 * U]`, flat across a forehead of about 70 mm radius, so their edges stand up to 4 mm off the bone. Narrowed to 0.4 they hide; that mends nothing. **(verified: the slivers go at `frontalis_w = 0.4`; the 4 mm is arithmetic from the ring's width)**

**[F04] The upper border on bare bone reads as a cap.** R2's first open question, now answered by the user: the hairline. **(verified, by eye, `reels/out/skull-brow-plain.png`)**

**[F05] The borders stand on a person's landmarks.** The lower border runs the cheek's arch (`zq`), the orbit's outer bar and rim (`psout`) and the nasal root (`nzP`); the upper one eased to a braincase ring. Every casting has these functions, and on a muzzle they stand where a person's rule does not expect them. **(verified for the functions; the creature's fault is inference until drawn on the new key)**

**[F06] The measures sheet could not be judged.** One column of 24 rows, framed too close. **(verified)**

---

## Decisions {#decisions}

**[B01] The sheet is rebuilt on the engine's cast.** The skull's block keeps only the sheet's layout: its borders and a smooth written surface between them. The depth arithmetic (`bkr`, the face solve, the knots, the bridge) is taken out. The sheet is cast onto the braincase, the face's loft, the orbit's rims, the cheek's arches, the temple's fan and the forehead's strips, bone at the looked-up depth by place and muscle thinner, with the part's own bridge.

**[B02] The forehead strips are mended in place.** They are made to lie on the bone, by narrower strips side by side or by a shape that follows the braincase, keeping each strip's ends, its pull and its params, so no pose or expression moves differently. `bwfw` is removed. Every look that moves is listed with its diff before it is accepted, and none is accepted for a change in how a muscle acts.

**[B03] The upper border is the hairline.** It runs on the braincase at the hairline's height at the middle and down the temple's recess to the rear border, a measure of the head's (`hairline`, with the plain person's as default). `notes/skin/brow.md` is changed in the same turn, with the other changes B2 recorded at its foot.

**[B04] Borders are read from each casting's own landmarks, and checked on each.** Before any sheet is drawn for a creature, its border points are printed and looked at on its bone. A creature whose landmark does not exist as a person's does (a muzzle's root, a horn's base) gets its border from its own bone, written as that casting's measure.

**[B05] The measures are offsets on the cast sheet.** `brow_full`, `temple_full` and `temple_pit` are the cast's offset by place; `fore_lines` and `frown_lines` stay toned art. Their ranges and the plain person's values are R2's.

**[B06] The borders get the flesh's depth.** Each free border hangs a wall as deep as the flesh there, so the part reads as flesh and not as a shell. This answers the user's "very thin sheet".

**[B07] No sheet is shown that is known to fail.** Before a sheet goes to the user, a count by pixel from five views finds no bone or muscle color inside the sheet's outline, on the plain person, on each bone measure low and high, and on each of the five creatures. A red count is worked, not reported.

**[B08] The sheets.** `Scripts/make-brow-sheets.sh` keeps `plain`. `measures` becomes a grid, low beside high, framed on the whole upper face. `creatures` frames each head whole. A fourth, `jobs`, sets his head beside ruled photographs, read from `/tmp` with each license read first and none kept.

---

## Open Questions {#open-questions}

- **How the strips are mended.** Several narrow lofts, or a shell on the braincase as the fan is. A shell does not move with the brow's points; whether the strips' pull is drawn by their shape or only by the brow they end on is to be read in the skull before choosing.
- **The hairline on a creature.** A creature has no hairline. The upper border there is the poll or the horn's base; which, by creature, is settled on the creature's bone under [B04].

---

## Non-goals {#non-goals}

- **Not tuning B2's formula.** It is replaced, not mended.
- **Not the eye.** B1 is done; only its outer edge's stand-out under the brow is kept.
- **Not the scalp, the cheek or the nose.** Their parts have their own rule sheets.
- **No muscle acts differently.** [B02].

---

## Exit {#exit}

**An arc**, `skin-brow-cast`, after `skin-sheet-cast` lands. Its first steps, as raw material:

1. The strips mended, with the looks that move listed and accepted one by one.
2. The brow's sheet as layout only, cast, with the hairline border and the walls, on the plain person; the pixel count from five views.
3. The measures as offsets, and the measures sheet as a grid.
4. Each creature's borders printed and looked at, then its sheet; the creatures sheet.
5. Jobs's rows from photographs, each within 5%.
6. `notes/skin/brow.md` and `notes/skin-run.md` changed to match; B2's row to `review` only when every line of its bar passes.

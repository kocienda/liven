# The brow's, the forehead's and the temple's skin: rule sheet

Step R2 of `notes/skin-run.md`, written on 2026-12-13 to the template in `notes/skin/README.md`, on the pattern of `notes/skin/eye.md`. Nothing is drawn by this step.

Lengths are given two ways, as in the eye's sheet: in mm on a real adult head, as looked up, and in the skull's own rulers, the orbit's radius (`qor`, 18 mm on a skull 180 mm long) and the skull's unit (`U`, its length). One mm is `U / 180`, which B1 already writes as `psmm`. A number with no source beside it in sections 3 and 4 is from the sources of section 11; where a number could not be found the entry says "not found", and section 11 lists it.

## 1. What it is, and where it ends

This part is the skin of the upper third of the face: the roll of skin and fat over each orbit's upper rim that a brow's hair stands on, the flat between the two rolls over the nose's root, the forehead above them as far as the scalp, and on each side the temple, the shallow hollow between the forehead's edge, the orbit's outer rim and the cheekbone's arch. Over the forehead it is thick skin on a thin sheet of muscle that slides on bone, tied down only at its edges. Over the temple it is thin skin stretched from one edge of bone to another across a muscle, so the temple is a span and not a cover: it is hollow or full by what lies under the span.

The brow's hair (H4), the scalp's hairline (H1) and the bone's own shape (the braincase's front, the ridge `brow`) are not this part's. A forehead's slope and height are the skull's; this part is the skin laid on them.

**Borders.** Each is a line placed from the skull.

| Border | Where it runs | Placed from | Shared with |
|---|---|---|---|
| Lower, over each eye | along the orbit's upper rim, from above the inner corner to the rim's outer side | the eye's upper border, `orS(a, 1.04, h, s)` for `a` from 150 to 30. **Built by B1** as the still skin's outer edge, `psout(r)`, and taken as it stands, but for its depth: B1 left that edge in the bone (`psol`) with no neighbor to meet, and this part's build stands it at this part's depth `h` there (section 9) | eye (B1) |
| Lower, at each eye's outer side | down the rim's outer side from above the outer corner to its level | `orS(a, 1.04, h, s)` for `a` from 30 to 0, ending at the rim's outer corner, `ecO` | eye (B1) |
| Lower, across the root | level across the nose's root, between the two eyes' borders at `a` = 150 | the upper end of the nasal bones (mesh `nasal-bones`, the root's `nzur` and its measures), where the bridge is deepest in profile | nose (R3) |
| Lower, the temple's foot | along the upper edge of the cheekbone's arch, from the bar behind the orbit back to before the ear | `zq(s, k)` for `k` from 0 to 0.72, stood off the arch by the depth there | cheek (R4) forward, jaw (R7) behind |
| Rear, the temple's | up from the arch before the ear to the temple's upper line | from `zq(s, 0.72)`, where the ear's front muscle rises (`auAO`), straight up the braincase's side to the fan's upper edge | ear (R8) below, vault (R9) above |
| Upper | across the braincase from one temple's rear border to the other, behind where the forehead's muscle rises | one ring of the braincase, `bP(sv, a)`, **to add** as `fvs` = 0.8 (the strips rise at 0.88: `frO`), from the fan's upper edge on one side over the top to the other | vault (R9) |

Three things about these lines.

- The upper border is on bone and is not the hairline. A hairline moves from person to person and with age; H1 draws it across this part or the vault wherever its measures put it. From the brow to the hairline is about 62 to 66 mm in two measured series; B2 checks that a ring at 0.8 lies behind that on the plain skull and moves `fvs` if it does not.
- Inside the part, the temple is divided from the forehead by the temple's upper line (section 4, line 5), which is no border: both sides of it are this part.
- Every border lies on bone or on a muscle that does not move. None crosses a hollow.

## 2. Anchors

Everything the part reads. All are in `reels/props/skull.toml` today unless the last column says "to add".

| What | Name in `reels/props/skull.toml` | What the part takes from it |
|---|---|---|
| The rulers | `U`, `qor`, `psmm` | every length |
| The braincase's surface | `bP(s, a)`, with `bR`, `bf`, `bwf`; mesh `braincase`; params `brain_l`, `brain_w`, `brain_h`, `brain_round`, `brain_peak`, `brain_fwd`, `brain_up`, `brain_tilt`, `waist` | the bone the forehead lies on: its slope, its height, its width and how far it is drawn in behind the orbits |
| The braincase's middle | `skWc` | the way "out from the bone" is counted, as the forehead's strips already count it |
| The face's surface | `fP(u, a)`; mesh `face` | the bone between the orbits and at the root |
| The brow ridge | mesh `brow` (a relief over `face`, one orbit radius and a little above the orbit's middle, `0.7 * qor` wide); param `brow` | the bone under the brow's roll and the flat between the brows; how far it overhangs the eye |
| Round the orbit | `orS(a, r, h, s)`, `orV(dv, h, s)`, `orD(a, r)`; `eO`, `en`, `eV`, `eL`; param `orbit_rim` | the lower borders, and every place of the brow's roll |
| The eye's built border | `psout(r)`, `psrimp(r)`, `ecO`, `ecI`; params `psor`, `psol`; meshes `still-skin-r`, `still-skin-l` | the line this part meets the eye on, as B1 built it |
| The brow's line | `brI(s)`, `brM(s)`, `brE(s)`; `er(5)` to `er(10)`; groups `brow-i-$n`, `brow-m-$n`, `brow-e-$n`; params `brow_out`, `brow_round`, `brow_up`, `brow_tilt`, `brow_arch`, `brow_peak`; meshes `brow-line-i-$n`, `brow-line-e-$n` | where the roll's crest runs: the roll follows the line, so a high, low, tilted or arched brow moves the skin with it |
| The forehead's muscle | `frO(k, s)`, `frM(k, s)`, `frK`; meshes `frontalis-i-$n`, `frontalis-m-$n`, `frontalis-e-$n`; param `frontalis_w` | where the muscle rises (the upper border stands behind it), where its outer edge is (the forehead's lines stop there), and what lifts the brow (section 8) |
| The frowner and the one between the brows | `coO(s)`; meshes `corrugator-$n`, `procerus` | where the frown's lines stand and what makes them |
| The temple's muscle | `teO(s)`, `tfr`; meshes `temporalis-fan-$n`, `temporalis-ray-$n-$k`, `temporalis-$n` | the fan the temple's skin spans over, its upper edge, and the belly that swells in a clench |
| The temple's upper line | none as a name; the fan's upper edge is drawn but not written as a curve. **To add** as `tlP(k, s)`: the fan's upper arc from behind the brow up and back, `k` from 0 at the orbit's outer rim to 1 at the rear border | the forehead's edge, the temple's upper bound, and where the forehead's lines stop |
| The bar behind the orbit | `zb(s, k)`; mesh `orbit-bar`; params `orbit_bar`, `orbit_spur`, mesh `orbit-spur` | the temple's front bound; on a creature with no bar, the open space the temple's skin must close |
| The cheekbone's arch | `zq(s, k)`; mesh `arch`, `arch-root` | the temple's foot |
| The ear's root and its muscles over the temple | `auO(s)`, `auAO(s)`, `auSO(s)`; meshes `auricular-a-$n`, `auricular-s-$n` | the rear border; thin muscles under the temple's skin that must not ridge it |
| A creature's top | meshes `crest`, `horn`; params `crest`, `nuchal`, `horn`, `horn_at`, `horn_out` | the midline crest a dog's and a cat's chewing muscles meet on; a cow's horn roots |
| Where skin is held | `skin_points`: the orbit's outer rim held; the brow's three points and the crown held loosely | section 8 |
| The middle of the forehead between the brows | none; **to add** as `glP`: the face's or the braincase's surface on the middle line at the height of `brI` | the flat between the brows, and the frown's lines |
| The forehead's turn | none; **to add** as `feP(s)`: the braincase's surface above `brM(s)`, a third of the way from the brow to the upper border | where the forehead's lower plane bends into its upper one, and where the bone is fullest |
| Skin's depth at each of this part's places | none; **to add** as `let`s in mm: the table of section 3, form 1 | every form's stand-off from bone |

## 3. Forms

Eleven forms. The first seven are everyone's; 8 to 11 are creatures', each written as a measure that every head has and a person holds at 0.

**1. The cover, and its depths.** The part's skin over bone wherever nothing else is said. Under the skin is a layer of fat in compartments, then the forehead's muscle (about 1 mm thick, by the finer measures), then a loose plane the muscle slides on, then bone.

Skin to bone, adult means, mm. Where two sources differ both are given, and the value the part is written at is the third column.

| Place | Looked up | Written |
|---|---|---|
| Between the brows (glabella) | 5.5 pooled; 6 to 7.5 in two single series, rising with weight | 5.5 |
| 10 mm above it | 4.5 to 5 in one series, 6 to 6.5 in another | 5.5 |
| The forehead's fullest place (the eminence) | 5.5 to 6.5 | 6 |
| Over the rim at the orbit's middle | 7 pooled; 8.5 to 10 in one series. By ultrasound along the rim: 6.6 over the inner corner, 6.4 at the pupil, 5.3 over the outer corner | 7 at the middle, 6.5 inner, 5.5 outer, before `brow_full` |
| The orbit's outer rim | 4.5 to 5 by ultrasound; 8 to 10.5 in one CT series | 5 |
| The forehead's edge at the temple's upper line | 6 | 6 |
| The arch at its widest | 7.5 pooled | 7.5 |
| The crown, for the upper border | 5 | 5.5 at the border |

The skin itself is thickest here of the whole face: about 1.1 to 1.5 mm on the forehead and between the brows, 0.2 to 0.3 less at the temple, and half that on the lid. So the step from brow skin to lid skin that the eye's sheet found is real from this side too.

Men's depths run under 1 mm more than women's at the middle line; the forehead's own depth hardly moves with weight (about 0.3 mm from lean to heavy at 10 mm above the brows), where between the brows it moves about 1 mm. So the forehead takes no fullness measure of its own.

**2. The brow's roll.** A low rounded ridge of skin over each orbit's upper rim, the form a brow's hair stands on. It is what `brow_full` sets.
- *Under it:* the bone's ridge (`brow`) under its inner half to two thirds only; a pad of fat on the bone under the muscle along its outer two thirds; the ring round the eye and the forehead's muscle woven together over that.
- *Where:* its crest runs along the brow's line, `brI` to `brM` to `brE`. So on the plain person it stands a little above the rim, and a casting's `brow_up` moves it. The usual statement is that a man's brow lies on the rim, flat and heavy, and a woman's above it and arched, measured as about 2.5 mm higher in one series of 320; both are places of the line's measures and neither is a type.
- *Size:* 50 to 55 mm long and 13 to 15 mm tall. The pad is thinner at its inner end and thicker at its outer; its thickness in mm was not found.
- *Meets:* the eye along the lower border, where its under side turns in over the eye's upper hollow or roll (the eye's form 2); the forehead above softly, across the groove of line 4 where the bone has a ridge; the flat between the brows softly; the temple at its tail, where it runs out on the orbit's outer rim and the skin is held to bone.

**3. The flat between the brows.** The skin over the middle of the bone's ridge, from one brow's head to the other, down to the root.
- *Under it:* bone, the frowners' inner ends and the one between the brows (`procerus`, about 14 mm wide and 1 mm thick here).
- *Where:* about `glP`, between `brI(1)` and `brI(-1)`, down to the border across the root.
- *Meets:* the nose at the root, where the profile is deepest. The angle there, from the forehead's line to the nose's, is about 134 degrees in men and 139 in women in one series; it is set by the bone and the nose (R3), not by a measure here.

**4. The forehead's lower plane.** From the brows up to the turn (`feP`): the stretch that in profile leans back from the ridge.
- *Under it:* the braincase's front. On a skull it leans about 73 degrees from level in young men and 77 in young women, and runs about 25 to 27 mm before it bends.
- *Meets:* the upper plane at the turn, softly.

**5. The forehead's upper plane.** From the turn up and back to the upper border, leaning about 53 to 56 degrees from level on the bone.
- *Under it:* the braincase, fullest at one or two low rounded bosses beside the middle line, more marked on a child's and a woman's forehead. They are the bone's (`brain_round`); the skin adds an even 6 mm.
- *Meets:* the vault at the upper border, with no change of slope.

**6. The forehead's side.** Where the forehead turns from facing front to facing sideways, along the temple's upper line.
- *Under it:* bone, and the outer edge of the forehead's muscle, which ends or thins at this line.
- *Meets:* the temple across line 5.

**7. The temple.** A shallow dish facing sideways and a little forward.
- *Its bounds:* the temple's upper line above (`tlP`), the orbit's outer rim in front (`zb`), the arch below (`zq`), and behind, where the hair begins on a person, the rear border.
- *Under it, from the skin in:* thin skin with very little fat; a thin sheet with the ear's front and upper muscles in it; a tough sheet stretched like a drumhead from the upper line down to the arch, which splits in two a few cm above the arch round a pad of fat; a second, deeper pad that is the cheek's fat pad reaching up; and the chewing muscle's fan (`temporalis-fan-$n`), about 8 mm thick relaxed and 10 clenched by ultrasound.
- *What it is:* a span. The skin lies on the stretched sheet, and the sheet runs from bone to bone. With the muscle and the pads full the span is level or a little proud; lean, old or wasted, the muscle and the pads shrink and the span sinks between its four bounds, most in its front two thirds, and the bounds stand out as edges. That is what `temple_full` sets. One figure for a hollow temple's sink is about 4 mm, from a single unconfirmed report. With age the fat thins in the upper and middle temple and gathers low, over the arch.
- *Depth:* no single skin-to-bone figure for the temple's middle was found. It is written from its bounds: the span starts at each bound at that bound's depth (6 at the upper line, 5 at the outer rim, 7.5 at the arch) and is never closer to the fan than 2 mm.
- *Meets:* the forehead across the upper line; the eye's outer border on the rim; the cheek along the arch, which shows as a level edge under a hollow temple.

**8. The pit above a grazer's eye** (by `temple_pit`; 0 on a person). Handed here by the eye's sheet. On a horse, a deep dimple behind the orbit and above the arch, which holds a pad of fat that is one with the fat round the eyeball. The pit is the front of the temple's hollow, walled in front by the bar behind the orbit and inside by the crest that forks forward from the skull's middle line to that bar. No source read says in as many words that it deepens with age or leanness or moves as the horse chews; the jaw's coronoid point stands up into that hollow, which is the anatomy that would make it move. Its size in mm was not found.

**9. The stop** (by the bone; no skin measure). On a dog, the step down from the forehead to the muzzle between the eyes, with a furrow down the forehead's middle; strongest in a short-faced dog, whose forehead is wide and domed, and slight in a long-faced one. It is the skull's `brain_fwd`, `brain_up` and `muzzle_drop` and the skin follows. An angle for it was not found.

**10. The top of the head as muscle** (by the bone's `crest` and the fan). On a dog and a cat the temple is not on the side: the two fans meet on the skull's middle line, on a crest in a large long-headed dog, and the top of the head between the ears is their two bellies with a furrow or a ridge between. In a short-faced dog the crest is gone and the fans lie apart with rounded bone between. So on these creatures the temple's upper line runs to the middle line and form 5 has no bone showing. A cow is the opposite: its forehead is bone and sinus over the whole top of the head, half the skull's length, four-sided and widest at the orbits, with a dip in its middle and its highest point at the poll between the horns, and its temple is a narrow deep pocket on the side below the horn's root.

**11. A creature's brow** (by `brow_full`, `brow_tuft` of H4 and the bone's `orbit_spur`). None of the five has a brow of hair or a roll as a person's. A horse's upper rim is a bony arch (its bar) with skin close on it. A dog has a bump of skin and muscle over the eye that it can raise, which reads as a brow; on some coats a tan spot marks it. A dog's and a cat's orbit is open behind in the bone and closed by a band; the temple's skin runs straight across that band from the brow to the arch. Feeler hairs stand over the eye on all five, usually above its inner part; counts were not found from a source that can be cited. They are H5's.

## 4. Creases and lines

**1. The forehead's level lines** (by `fore_lines`; 0 on the plain person at rest).
- *Run:* across the forehead, square to the muscle's fibers, between the brows' rolls and the hairline, from one temple's upper line to the other and no farther, since the muscle ends there.
- *Made by:* the forehead's muscle, which has no hold on bone above: it ends in the skin of the brows, so when it shortens the skin over it folds. Lines stay at rest where the skin has folded for years.
- *Shape:* straight and level on about four in ten foreheads and wavy on about six in ten in one series of 31, the wavy ones where the muscle's two halves part in the middle of the forehead and each lifts its own side, so each line dips at the middle line like a gull's wings. The parting starts about 35 mm above the rim on average and a third of women have none. A forehead whose muscle is strong only in the middle has a short stack of lines there; one strong only over the outer brows has two stacks.
- *Where the deepest stands:* one study found the deepest middle line on the floor of the fat under the muscle, about 15 mm above the rim at the middle line and 30 at its outer ends.
- *Not found:* how many lines there usually are, how far apart, and the age they set.
- *Marked:* under a pull they are **M3**'s; the age that holds them at rest is **C2**'s; the form and its measure are here.

**2. The frown's upright lines** (by `frown_lines`; 0 on the plain person at rest).
- *Run:* upright or leaning a little outward at the top, between the brows' heads, one or two a side; two alone is the commonest named pattern in the series found, at about four in ten, and neither series is of a whole people.
- *Made by:* the frowner (`corrugator-$n`), which rises on bone beside the root (`coO`) and ends in the skin over the brow's middle, and draws the brow's head in and down. The lines stand where the skin is gathered, between `brI(1)` and `brI(-1)`.
- *Not found:* their distance from the middle line.
- *Marked:* **M3** under a pull, **C2** at rest by age.

**3. The line across the root.** A level crease at the lower border across the root, made by the one between the brows drawing the skin down. **M3** and **C2**; on the border with the nose, and this part's.

**4. The groove over the ridge.** A shallow level dip between the bone's ridge and the forehead's fullness above it. It is there where the bone has a ridge (`brow` above about 0.01) and absent on a smooth forehead; it is the bone showing through even skin and takes no measure. With age the forehead's profile above the brow goes from rounded to dished, which is C2's.

**5. The temple's upper line.** Not a crease: the edge where the forehead's side turns into the temple, on `tlP`. On a full temple it is a soft turn; on a hollow one it is a clear edge with the temple's dish under it. The skin is tied to bone along it, hardest at its front end by the brow's tail, where every tie of the temple meets.

**6. The orbit's outer rim.** The temple's front edge, the eye's outer border. On a hollow temple it stands as a ridge between the eye and the dish.

**7. The vessel on the temple.** An artery comes up before the ear, forks about 5 cm above the arch, and sends a winding branch up and forward at about 60 degrees to reach the forehead 15 to 20 mm above the brow's tail. On a lean or old temple it stands as a winding cord. Named here; not given a measure (section 12). No source described the forehead's veins as a thing seen on the surface.

## 5. Measures

**Carried, set by earlier stages** (`reels/props/skull.toml`, the plain person's value in brackets). The skin reads them and writes none of them again.

- *The bone's:* `brow` (0.04; 0.012 until B2's quest, see the last section), `orbit_rim` (0), `brain_l` (1), `brain_w` (0.72), `brain_h` (0.69), `brain_round` (2), `brain_peak` (0.47), `brain_fwd` (0.03), `brain_up` (-0.01), `brain_tilt` (2), `waist` (0), `crest` (0), `horn` (0), `orbit_bar` (1), `orbit_spur` (0).
- *The brow's line:* `brow_out` (1.41), `brow_round` (0), `brow_up` (0), `brow_tilt` (0), `brow_arch` (0.2), `brow_peak` (0).
- *The muscles':* `frontalis_w` (1; the `human` casting gives 0.8), and the pulls of section 8.
- *The hair's, named in the method notes and built later:* `brow_len`, `brow_head`, `brow_body`, `brow_tail`, `brow_gap`, `brow_lie`, `brow_dense`, `brow_color`, `brow_tuft` (H4); `hl_c`, `hl_r` (H1).

**The skin's own.** Five, all new.

| Measure | What it changes | Range | Plain person | Moves |
|---|---|---|---|---|
| `brow_full` | the brow's roll: the fat over the rim, most over its outer two thirds. 0 is skin close on the rim, the rim's edge showing; 1 a heavy roll that overhangs the eye's upper hollow | 0 to 1 | 0.4 | form 2; the depth over the rim, from 5 mm at 0 through 7 at 0.4 to 10 at 1 at the orbit's middle |
| `temple_full` | the temple's span: 0 sunk between its bounds, 0.5 level from bound to bound, 1 a little proud | 0 to 1 | 0.5 | form 7; how sharp lines 5 and 6 and the arch's edge are. At 0 the span sinks 4 mm at its deepest, in its front two thirds; at 1 it stands 2 mm proud |
| `temple_pit` | a grazer's pit behind the orbit: how deep the front of the temple is sunk behind the bar | 0 to 1 | 0 | form 8 |
| `fore_lines` | the forehead's level lines at rest: how deep | 0 to 1 | 0 | line 1 |
| `frown_lines` | the frown's upright lines at rest, and the line across the root at half: how deep | 0 to 1 | 0 | lines 2 and 3 |

Places in the range, as examples only:

- *A heavy brow:* `brow_full` 0.8 on a bone `brow` of 0.02 and up, with the brow's line low (`brow_up` below 0). The eye under it reads deep-set, which the eye's sheet already says is the bone's.
- *A bare, high brow:* `brow_full` 0.2, `brow_up` 0.1, `brow_arch` 0.3.
- *A gaunt head:* `temple_full` 0.1, with the cheek's own measures low (R4). The forehead does not change: it has almost no fat to lose.
- *A full young face:* `temple_full` 0.7, `brow_full` 0.5.
- *A high, a low, a sloping or a domed forehead:* not skin measures. They are the braincase's `brain_h`, `brain_up`, `brain_tilt`, `brain_fwd` and `brain_round`, and where the hairline stands (`hl_c`).
- *A lined forehead:* `fore_lines` 0.6; the lines' shape follows the muscle, straight or dipping at the middle (section 12).

No measure here is a mark of a people, a sex, an age or an illness by itself: each is continuous and any person takes any amount of each.

## 6. Across the creatures

The castings are the templates of `reels/skull-castings.liven`. Looked-up facts are from section 11; the rest is what the casting already holds.

| Creature | What the part is | Measures and values | Forms a person does not have |
|---|---|---|---|
| Person | all of sections 3 and 4 | the plain values of section 5 | none |
| Horse | a broad, nearly flat forehead between eyes set on the sides, widest of the skull's top, over a sinus; no brow, the upper rim a bony arch with skin close on it; the temple a hollow behind that arch with the pit at its front; the ear's root high, just under the poll, on a plate that lies on the temple's muscle. Skin about 1.5 to 2.5 mm on the head by one caliper study | `brow_full` 0, `temple_full` 0.4, `temple_pit` 0.6, lines 0; the casting's `brow` 0, `brain_w` 0.19, `waist` 0.25, `crest` 0.006, `brow_out` 1.15 | the pit (form 8). When it raises its inner brow the skin over the eye's inner corner goes up and in and wrinkles, and the line over the eye turns from a curve to an angle: M2's and M3's |
| Cow | a very large flat forehead, half the skull's length, four-sided, widest at the orbits, a dip in its middle, the poll its highest point; horns rooted at its rear corners; thick lids; the temple a narrow pocket on the side under the horn's root. Skin 3 to 4 mm, and about 5 to 6 on the forehead by one unconfirmed figure; the hair on a bull's forehead often curls | `brow_full` 0.1, `temple_full` 0.5, `temple_pit` 0.2, lines 0; the casting's `brain_w` 0.3, `horn` 0.24, `horn_at` 0.14, `brow` 0 | the horn's root, which the skin runs up onto (the horn's own sheath is not skin's); furrows over the eyes in pain, M3's |
| Mouse | a short smooth top between large bare ears; no brow; the chewing muscle on the skull's side. Almost nothing was found: not the forehead's profile, the muscle's hold, or the skin's thickness | `brow_full` 0, `temple_full` 0.5, `temple_pit` 0, lines 0; the casting's `brain_w` 0.44, `waist` 0.5, `orbit_bar` 0 | none; it has the fewest forms of any |
| Dog | a forehead with a stop and a middle furrow (form 9); the top of the head two bellies of chewing muscle (form 10); a bump over each eye that rises at its inner end; no bar behind the orbit, so the temple's skin crosses a band from brow to arch. Skin about 2.3 mm between the brows on a beagle and about 4 on a dog bred for folds, whose folds are thick skin and no muscle's line | `brow_full` 0.5, `temple_full` 0.7, `temple_pit` 0, lines 0; the casting's `brow` 0.02, `crest` 0.02, `waist` 0.4, `orbit_bar` 0, `orbit_spur` 0.4, `brow_round` 50 | the stop; the muscle top; folds of thick skin on a heavy-skinned dog, named and not built until a casting asks |
| Cat | a short rounded forehead between large forward eyes and upright ears; the chewing muscles on the skull's top and sides to a low crest; a thin bar or a band behind the orbit. Nothing in mm was found | `brow_full` 0.1, `temple_full` 0.6, `temple_pit` 0, lines 0; the casting's `brain_w` 0.5, `crest` 0.006, `orbit_bar` 0.7 | the muscle top |

What carries across unchanged: the borders (the same lines on every skull), the cover's rule (skin a depth off bone, a span over the temple's muscle), the brow's roll following the brow's line, and the motion of section 8. What changes is where the temple's upper line runs: on a person along the braincase's side, on a dog and a cat up to the middle line, on a cow low on the side. That is the fan's own place on each skull, which `tlP` reads, and no second rule.

Depths on the creatures: no source gave skin-to-bone depth for any of the five. Each creature takes the person's depths scaled by its skull's unit, and B2's creature sheet is where that is judged.

## 7. Reading a person from photographs

The ruler is the iris, as for the eye, or for the large rows the distance between the pupils. F is a level front, face at rest; P is a true profile; Q is a three-quarter view.

| Measure | View | Ruled between | Written as | Spoiled by |
|---|---|---|---|---|
| `brow_full` | P first, then F under top light | in P, how far the brow's foremost skin stands ahead of the upper lid's edge, and whether the brow's under side shows as an overhang; in F, the shadow the roll throws on the lid at its outer end | overhang over iris width, set against the range's ends | raised or lowered brows; brow hair, which hides the roll's crest (read the skin's outline in P, not the hair); flat light |
| `temple_full` | F, checked in Q | in F, the head's outline at the level of the brow's tail against its outline at the orbit's outer rim and at the arch: a full temple's outline runs straight or bows out between them, a hollow one dips in | the dip or bow over the distance between the pupils; in Q, whether the temple's upper line and the outer rim show as edges | hair over the temple; a turned head; a clench; side light that makes any temple look sunk |
| `temple_pit` | a creature's P | the dimple's depth behind the orbit, by its shadow | against the range's ends | a chewing animal |
| `fore_lines` | F at rest, even light | the lines seen with the brows at rest: how many, how long against the forehead's width, how dark | depth by eye against the range's ends; shape noted as straight or dipping | raised brows (every forehead lines then); retouching; make-up; a fringe |
| `frown_lines` | F at rest | the upright lines between the brows' heads and the line across the root | the same | a frown, squinting in sun, glasses' shadows |

The bone's rows this part shows, read at the same time and set in the skull, not here: the forehead's height (brow's upper edge to hairline, over brow to nose's base; the hairline is H1's), its width between the temples' upper lines over the width across the arches, and its lean in P (the line from between the brows to the hairline against upright: about 12 degrees in women and 16 in men in one measured series, about 5 cited for another people).

What spoils every reading is as the eye's sheet says: a lens too near, a head turned more than about 5 degrees for a front row, any expression, retouching. A measure no picture shows cleanly is left at the plain value and the table says "blank".

**The rows B2 rules on Jobs.** From his two CC BY 2.0 pictures or better ones found for the step: the brow's overhang in profile; the temple's dip in the front outline; the forehead's lean in profile and its height and width, as checks on his skull, with any miss handed to the skull and not mended in the skin; his lines at rest, as seen. Each ruled row within 5%; a row that is a judgment against the range's ends says so and shows the photograph's shadow beside the drawing's. His temples and lines are read as they are in the pictures chosen, which the notes' rule covers: accuracy is not a push, and nothing is pushed past what is ruled.

## 8. Motion

Built in M1 to M3. Written now so the build leaves the right things free.

| Muscle or pull | Moves | How | Must stay whole |
|---|---|---|---|
| The forehead's lifter, `frontalis`, and its inner and outer parts | the brow's points up, the roll with them, and the forehead's skin gathered above | the lower forehead's skin travels up toward the hairline; on about four in ten people the upper forehead's also travels down, the two meeting about six tenths of the way from brow to hairline. The level lines appear (line 1, M3). The roll thins a little as it rises and the eye's fold is drawn up with it | a raised brow does not ridge (M2's bar); the upper border does not move; the lines stop at the temple's upper line; one side or one end rises alone |
| The frowner, `corrugator` | the brow's head in and down | the flat between the brows is gathered into the upright lines (line 2, M3); the roll's inner end thickens and overhangs the inner corner | the root stays put; the two brows do not cross the middle line (`brC` already holds the line to its side) |
| The one between the brows, `procerus` | both heads down and a little together | the line across the root (line 3, M3) | the nose's bridge, which is held |
| The ring's outer part, `orbicularis_orbital` | the brow's tail down | the roll's outer end comes down over the eye's outer corner | the outer rim's hold; the temple does not move |
| The chewing muscle, `temporalis` and `masseter` | the temple's span | in a clench the fan thickens by about 2 mm and the span rises with it, most just above the arch; on a grazer the pit moves as it chews. M1's | the temple's bounds stay edges of bone; the span never dips inside the fan |
| The ear's muscles, `auricular_a`, `auricular_s` | on a person almost nothing; on a creature the ear's root and the skin before it | the temple's rear border goes with the ear's root | no ridge over the thin muscles |
| A dog's inner brow | the bump over the eye, up and toward the middle | the eye looks larger; M2's, a pose over a pull that is there | the stop |

Held and free. The skull's `skin_points` already say: the orbit's outer rim is held; the brow's three points and the crown are held loosely. This part adds: held along the temple's upper line, hardest at its front end by the brow's tail, where the temple's ties meet; held along the arch's upper edge; held at the root; free over the whole forehead between those, where the skin goes with its muscle over the bone; and the temple's span free of the fan under it, since the fan moves under the stretched sheet and the skin does not go with it.

Written in the pose where the skin is most gathered, as section 9's first rule asks: the brows at rest. A raised brow gathers the forehead's skin, which a still sheet cannot do by stretching; that is M2's to solve and is named as a gap below.

## 9. Means

**What B1 taught, taken as given.** The eye passed when it was built as a few plain pieces, as the craft builds one, with its fine lines painted and its tones softened: skin that does not move is a still sheet written as rings in space, worked once at rest; a mesh's `soften` clears tone patches; an edge that must meet another exactly is not asked for, the two overlap; and what moves is a part that turns, not a surface worked again in each frame. This part is larger and simpler than the eye, and almost all of it is still.

**The pieces.**

- **One still sheet for the whole part,** `brow-skin`, across both sides. A mesh written as rings in space needs closed rings, and this part is an open patch, so each ring is an upright loop: up the skin from the lower border to the upper border, and back down inside the bone, where it is never seen. The rings run from one temple's rear border across the forehead to the other. Its `fn` gives, at each place of the patch, the bone's own surface there (`bP`, `fP`, `orS`, the fan) stood off by this part's depth, so the sheet follows this head's bone and no number is a person's. `soften` is set as the eye's lids' is. The first and last rings, the temples' rear borders, are landed by `land` on the braincase and the fan.
- **The depth is one function of the place, inside this part only:** the table of form 1 at its named places, blended between them, with `brow_full` added along the brow's line and falling off above and below it over the roll's 13 to 15 mm.
- **The temple is a span and not an offset.** Between its four bounds the sheet is the smooth surface through the bounds' own depths, bowed in or out by `temple_full` and held 2 mm clear of the fan. An offset of the fan would print the fan's rays and edge through the skin, which is the envelope the three rejected rounds were.
- **The brow's roll is the sheet's own shape,** not a relief and not a mesh under the skin: the depth function carries it. Its under side, where it turns in over the eye, is the last few mm before the lower border.
- **The lower border, with the eye.** B1's still skin ends on the line `psout`, in the bone. B2 stands that outer edge out to this part's depth along the borders the two share (the upper rim and the outer rim above the outer corner), behind a param whose default leaves it where B1 put it, and runs this sheet's lower edge a little past the line and under the eye's sheet, so the two lap and neither needs to meet the other to a hair. Which laps which is settled by eye in B2's first hour. This is the piece B1 deferred to "the neighbor's skin", and with it the eye's profile and inner three-quarter view can be judged.
- **The other borders** are left as the sheet's edge on its line with a short skirt past it into the neighbor's ground, for the vault, the ear, the cheek and the nose to lap in turn. J1 proves the join on three parts.
- **The lines** (the forehead's, the frown's, the root's) are toned art on the sheet, as the eye's crease and groove are, their darkness by their measure and nothing drawn at 0. The temple's upper line and the outer rim are the sheet's own shape and are not painted.
- **A creature's pit** is the span of the temple sunk at its front by `temple_pit`; the stop and the muscle top are the bone's and the fan's, which the sheet follows.
- **No pads as meshes, no shell, no wrap.** The fat here is the depth function. A wrap over the bone and the fan would be the envelope again.

**What may be the engine's, to be found in B2's first hour and not guessed here.** Each is a brief if it proves so; engine work is in scope.

1. *An open patch.* A loop half buried in bone spends half its vertices unseen and turns sharply at both borders, where a tone may break. If the buried half costs a load or marks the borders, the engine wants a surface written as an open grid with four free edges. That would also serve the cheek, the jaw and the neck.
2. *A raised brow gathers skin.* The forehead's skin shortens by up to 10 mm when the brow rises (`eaI` lifts a brow's point 0.055 of the skull's length), and a still sheet cannot shorten. For M2: either the sheet's lower band is carried by the brow's parts, or its `fn` reads the brow's lift and is worked again as it moves, which B1 found slow. Nothing is built for it in B2, but B2 leaves the brow's parts free to carry a band.
3. *No section through a mesh of rings in space.* The eye's trial found that such a mesh refuses `cut`. This part's depths are read from the formula and, on the middle line, from the profile's outline against the bone's.

## 10. The build's sheets and bar

Beyond the build step's shape in `notes/skin-run.md`:

- **The first hour.** The sheet alone, with no roll, no temple rule and no lines: bone stood off by one depth, drawn on the skull from the front, at three-quarters and in profile, to learn whether upright loops make a sound patch, what it costs to load, and how it laps the eye's sheet. If it fails for cause 1 above, B2 stops there with a brief.
- **Views.** Front first and largest: the upper third of the face on the skull, with B1's eyes drawn and the bone and muscle below the eyes showing, so that it is seen to be a part and no whole head. Then three-quarter from both sides and profile. Then from above, which shows the temples' dishes and the forehead's turn better than any other view, and from 35 degrees below, which shows the brow's overhang. **The eye's profile and inner three-quarter view, which B1 could not judge, are judged on this sheet.**
- **The variants sheet.** Each of the five measures low and high alone. Then the bone's and the line's measures that move this part, one each way: `brow` (the ridge), `brow_up`, `brow_arch`, `brain_tilt`, `waist`. Then two pairs that must not be confused: a heavy brow from `brow_full` against one from the bone's `brow`, and a hollow temple against a narrow forehead (`waist`).
- **The test from the front.** With the eyes below it and nothing else of the face, a person shown the sheet says "a forehead" and can say which of two neighbors has the heavy brow and which the hollow temples, with no caption. A forehead that reads as a cap, a visor or a helmet over the eyes fails, whatever its numbers; so does one on which the fan, the strips of the forehead's muscle or the ridge's ends print through as shapes.
- **Numbers.** Each depth of form 1's table within 1 mm, by the formula and on the middle line by the profile's outline. Nothing of bone or muscle outside the sheet, by pixel, from the five views. The lap with the eye's sheet shows no gap, no bone and no inside color from any of the five views, by pixel against the same view with the gap plugged. The brow's roll 13 to 15 mm tall at `brow_full` 0.4. The temple's sink 4 mm at `temple_full` 0 and its span never under 2 mm from the fan. Jobs's rows within 5%. `./check-looks` unchanged, with every new param at its default.
- **The creatures.** Each of the five with its own values from section 6, beside the same head with the person's values. The dog and the cat are the test of the temple's upper line running to the middle; the horse of the pit; the cow of the horn's root.
- **Cost.** The skull with this part drawn loads within twice the skull with the eyes alone (463 ms cold at B1's close), and a skull that draws neither loads as it did.

## 11. Sources

Facts only were taken, each put in our own words and round numbers. No text, table or figure of any source is in the tree. Searches named anatomy and species alone and nothing of the project or its people; one search carried three surnames of a paper's authors, and nothing here rests on it. EyeWiki was not opened. Most pages were read through a fetch that summarizes a page, so "read" below means read that way; two are marked as read directly. StatPearls and PubMed refused every fetch and nothing here is from them.

**The person.**

| Source | License | Taken from it |
|---|---|---|
| "Global facial soft tissue thicknesses for craniofacial identification (2023)", Int J Legal Med 138(2):519–535. First two thirds read | CC BY 4.0 | pooled depths between the brows, at the root, over the rim, at the arch and the crown; the small difference between the sexes |
| Coşkun and others, soft tissue depth in Greek adults by CT, Int J Legal Med 2024. Read | CC BY 4.0 | depths at nine places of this part, by sex |
| Johari and others, middle-line depths by MRI in an Iranian sample, Open Dent J 2017. Read | CC BY 4.0 | depths by weight at three middle-line places |
| Lee and Kim, the region round the orbit by ultrasound, J Cosmet Dermatol 2025. Read | CC BY 4.0 | depths and skin thickness along the upper rim and at the outer rim |
| Meng and others, and Korzekwa and others, facial skin thickness by ultrasound, 2022 and 2025. Read | CC BY 4.0 | the skin's own thickness on the forehead, between the brows, at the temple and on the lid |
| Desyatnikova and others, forehead ultrasound anatomy (a letter), Aesthet Surg J 2024. Read | CC BY 4.0 | the forehead's layers and their thickness |
| de Sanctis Pecora and others, on the forehead's lines, Toxins 2025. Read | CC BY 4.0 | the muscle's shapes and the line patterns they make; which way the skin travels; the forehead by thirds |
| Cho and others, the one between the brows by ultrasound, Toxins 2019. Read | CC BY 4.0 | its width, thickness and depth |
| Hong and others, and Yi and others, the temple's layers, Life 2025 and J Cosmet Dermatol 2025. Read | CC BY 4.0 | the temple's layers, its two fat pads, what makes it hollow, the artery's and the vein's course |
| Pirri and others, head and neck muscles by ultrasound, Front Rehabil Sci 2021. Read | CC BY | the chewing muscle's thickness relaxed and clenched |
| Kabakcı and Bozkır, the notch over the orbit, Aesthetic Plast Surg 2025. Read | CC BY 4.0 | read for the notch's place, 21 to 23 mm from the middle line; no surface form was found for it and it is not used |
| Mishima and others, on the brow's height in Japanese men, Eplasty 2013. Read | CC BY | a brow's height at rest and held lifted |
| Bakri and others, forehead measures in one Saudi population, Open Dent J 2026; Ballin and others, the nose's angles, Braz J Otorhinolaryngol 2018. Read | CC BY 4.0 | forehead height and width; the angle at the root |
| Huang and others, the temple's fat compartments, Aesthet Surg J 2017. Read | CC BY-NC-ND 4.0; facts only | the temple's bounds and its ties |
| Kashkouli and others, anatomy round the orbit, J Curr Ophthalmol 2017. First three quarters read | CC BY-NC-ND 4.0; facts only | the brow's size and place by sex, its fat pad, its usual shape rules |
| Asaad and others, the brow's height with age, PRS Global Open 2019; Welter and others, the forehead's muscle, PRS Global Open 2022; Kashiyama and others, hairlines, PRS Global Open 2021. Read | CC BY-NC-ND 4.0; facts only | the brow's change with age; the muscle's size and thickness; forehead height and width |
| Oh and others, the forehead's lean in profile, Arch Plast Surg 2016; Yi, the forehead with age by CT, Arch Craniofac Surg 2015; Cha, depths in Korean adults, Korean J Orthod 2013. Read | CC BY-NC; facts only | the forehead's lean by sex and age, on skin and on bone; which sex is thicker where |
| Cotofana and others, the forehead's compartments, Plast Reconstr Surg 2017. Read directly, whole | all rights reserved; facts only | the forehead's layers; the fat's floor and where the deepest line stands on it; the veins' course |
| Choi and others, the forehead muscle's outer border, Aesthet Surg J 2016. Read | no open license stated; facts only | where the muscle ends at the side and how far the eye's ring laps it |
| van den Bosch and others, the lids' topography by sex and age, Br J Ophthalmol 1999. Text read | none stated; facts only | women's brows about 2.5 mm higher |
| Moqadam and others, on the forehead lines' shape, J Drugs Dermatol 2017. Abstract only | all rights reserved; one fact | straight against wavy lines, and what goes with each |
| Wikipedia: Brow ridge, Corrugator supercilii muscle, Superficial temporal artery | CC BY-SA 4.0; facts only, no wording | the ridge and the groove above it; the frowner's course; the artery's |

**The creatures.**

| Source | License | Taken from it |
|---|---|---|
| Sisson, *A Text-book of Veterinary Anatomy*, 1910, on Project Gutenberg. Sections read: the horse's, the ox's and the dog's skull, eye, ear and skin | taken as public domain by its age; no license statement was read, and it is to be confirmed before anything more than facts is used | nearly every fact of bone here for the horse, the cow and the dog: the forehead's shape, the sinus, the temple's bounds, the bar, the crest, the horn's root, skin thickness |
| Wathan and others, EquiFACS, PLoS ONE 2015. Read | CC BY 4.0 | the horse's inner brow raise and what it looks like; no brow ridge |
| Dalla Costa and others, the Horse Grimace Scale, PLoS ONE 2014. Read | CC BY 4.0 | that tension above the eye and at the chewing muscles are scored; its pictures were not read |
| Bremhorst and others, on dogs' brow movement, Front Psychol 2021. Read | CC BY 4.0 | the dog's inner brow muscle and what it does |
| Olsen and others, a horse's facial skin by caliper, Vet Res Commun 2026. Read | CC BY-NC-ND 4.0; facts only | skin thickness on a horse's head |
| Zanna and others, a dog's skin by ultrasound, Am J Vet Res 2012. Read directly, whole | all rights reserved; facts only | skin thickness between a dog's brows; folds as thick skin |
| Gleerup, a one-page summary of pain evaluation in cattle. Read directly | not stated; facts only | furrows over a cow's eyes in pain |
| A veterinary nomenclature entry on the horse's supraorbital fossa (IMAIOS) | all rights reserved; one fact | the pit and its fat |
| Wikipedia: Equine conformation, Dog anatomy, Cat anatomy, Cephalic index, Stop (dog), Sagittal crest, Whiskers, Grimace scale, House mouse | CC BY-SA 4.0; facts only, no wording | profiles, head shapes, the stop, the cat's chewing muscle, feeler hairs, the grimace scales' units |
| The project's own castings in `reels/skull-castings.liven` and the method notes | ours | each creature's bone |

**Through search summaries only, and so unconfirmed.** Each is marked where it is used or is not used at all: a hollow temple's sink of about 4 mm; the muscle's parting height; the frown patterns' shares; the frowner's measured size in three series that disagree; the brow's heights above the eye's corners; a cow's forehead skin at 5 to 6 mm; feeler hair counts.

**Looked for twice and not found.** None is guessed at in the sheet. By the user's word on the eye's sheet, what no source gives is measured on photographs and on the skull.

- A skin-to-bone depth at the temple's middle, and the two pads' thickness.
- The brow's fat pad's thickness, and any difference in it by sex.
- How far a brow ridge stands out, by sex, in mm; the groove's depth above it.
- How many level lines a forehead has, how far apart, and at what age each kind of line sets.
- The frown lines' distance from the middle line.
- A surface form made by the notch over the orbit; the forehead's veins as a thing seen.
- For the creatures: any skin-to-bone depth; the horse's pit's size and whether it deepens with age or moves in chewing; a dog's stop as an angle; a cat's forehead and crest; almost everything of a mouse; where each ear's root stands from the eye.

## 12. Open questions

1. **The upper border.** It is placed on a ring of the braincase behind where the forehead's muscle rises, not on the hairline, so a bald head and a low hairline are the same skin. Is that right?
2. **Lines at rest.** `fore_lines` and `frown_lines` are measures here, at 0 on the plain person, and B2 draws them on its variants sheet as paint, leaving C2 to raise them with age and M3 to move them. Or should B2 draw no line at all and leave both to C2?
3. **The eye's border.** B2 stands the outer edge of B1's still skin out to this part's depth where the two meet, behind a param whose default leaves B1's eye as approved. Is B2 free to do that, or is it J1's?
4. **Two things left without a measure:** the shape of the forehead's lines (straight, or dipping at the middle) and the vessel on a lean temple. Each could be one more measure. The recommendation is to add neither until a casting needs it.

## What B2's first build changed (2026-12-13, not passed; the quest's changes follow it)

The build is on the plain person only, behind `brow_skin` in `reels/props/skull.toml`. Where it differs from the sections above:

- **The upper border** is one smooth curve on the braincase, from the fan's top at the rear border easing to the ring `fvs` (0.8) at the middle. The border as worded above, the ring down to the fan and back along the fan's edge, drew a notched outline.
- **The rings are level loops** whose hidden stretch runs through the head, not upright loops. Both made a sound patch in the first hour; level rings give free edges that lap. No engine gap was found.
- **The temple's front bound** is the whole outer bar and rim from -45 to 45 degrees round the orbit, shared with the eye's border.
- **The lap is brow over eye.** While the brow's skin draws, the eye's still skin stands its outer edge out to the brow's depth less `bslap`, and the brow's skirt lies on the eye's own surface.
- **The forehead's muscle strips are narrowed under the skin** to 0.4 of their width. They are flat and 50 mm wide, so their edges stand up to 4 mm off the bone and show through flesh 6 mm deep. This hides a fault of the strips; it does not mend it.
- **The depth is measured from the braincase's center**, off the braincase or the face's bone, whichever stands farther, with a straight bridge over the dip between them. It knows no other bone: the orbit's rim and the cheek's arch are cleared only because the border stands on them. That is why `brow` = 0.03 shows bone through the sheet and why the five creatures fail.
- **The tones are smoothed over 16 mm** (`bssoft`), not the eye's 3, because the grid's cells beside the outer bar are sheared and their tone edge is ragged at 3. 16 was chosen by eye from 12, 16 and 22 (`notes/skin/brow-readings.md`, q115): narrower leaves streaks in the band under the brow, wider takes its darker tone away.
- **An edge wall** (`bsrim`, 5 mm) hangs from the open borders.


## What B2's quest changed (2026-12-14, done on the plain person)

The rounds are `notes/skin/brow-readings.md`. Where the part as built differs from the sections above and from the first build's notes:

- **The bone was changed, since the skin could not read as a brow over the bone it had.** `brow` is 0.04 on the plain person, a ridge of about 7 mm, where it was 0.012. The ridge is carried whole past the orbit's top and arched over each eye, `brow_arched` (1; 0 is the straight bar it was, which the older castings keep). It is trimmed toward its ends and lifted as it grows, `brow_end` (0.3), `brow_edge` (0.2), `brow_lift` (0.5), and its reach along the skin and its share of the orbit's ring are `brow_reach` (1) and `brow_ring` (0.2), so one number, `brow`, runs from a plain forehead to a Neanderthal's 0.1 with nothing else touched. The forehead has a roundness of its own, `fore_round` (3; 0 takes `brain_round`).
- **The socket is set back in the bone, which reopened B1.** `orbit_set` (0.039) and `orbit_set_in` (0.02) stand the face below the brow and beside the nose's pier back of the ring, `orbit_turn` is 55.8, `orbit_roof` (0.9) notches the braincase for it, and `eye_proud` (0.008) stands the eye 1.4 mm out of its seat. The eye's cornea is 16.8 mm behind the brow's crest. `notes/skin/eye-plain-readings.md`, "Reopened 2026-12-14".
- **The flesh's depth is 6 mm (`bsd`), with room for the brow's muscles that comes on from the border.** The room is 2.2 mm at a full ridge and rises over `bsroom` (5 mm), less where the ridge is lower (`bsroomp`), so the skin under the brow falls steeply for about 3 mm (`bsfall`) and then turns to the forehead at once. A stretch lying a hair on the lit side of a tone's edge is what made the band of shade ragged; smoothing does not cure it.
- **Under the border the skin steps down to its skirt in three even rings.** A mesh of rings in space is a uniform cubic through its rings, and one ring 7 mm off beside one 0.7 mm off overshot above the border as a lit sliver. The skin has `bsrings` (35) rings, the first four the skirt and the border.
- **The eye's skin stops short under the brow.** `brow_tuck` (4.5 mm) while the brow's skin draws, so the upper edge of the shade lies on the brow's skin; the brow's columns bend back toward the socket by `bsbend` (0.22), and the roll over the brow keeps `bsfoot` (0.7) of its height at its foot.
- **The muscles under the skin are thinned where they stood through it**: the frowner's lower end rises from the bone, the forehead's strips are thinner and narrower, each only while the skin draws.
- **Corrections to the first build's notes above.** The edge wall is off (`bsrim` 0): the borders are lapped or tucked. `brow` = 0.03 no longer shows bone: the skin follows the ridge as it grows, held at `brow` 0.05 and 0.1. The tones are smoothed over 16 mm.
- **Castings made before the quest are pinned** to the defaults they were made on, in `reels/skull-castings.liven` and in `reels/props/head.toml`'s use of its skull: `eye_proud`, `pst`, `orbit_set`, `orbit_set_in`, `fore_round`, `brow_end`, `brow_edge`, `brow_lift`, `brow_arched`, beside the `brow` and `orbit_turn` each already wrote. Each draws pixel for pixel what it drew. Fitting this part to a creature or to Jobs starts by lifting its pins.
- **The gate.** `Scripts/check-skin.sh` holds the brow's skin and the eye's at five settings: no crossing, no fold past 120 degrees, the brow's sharpest crease under 95, and the bone showing through no more than the baseline, 20 vertices and 34, all outside the border or at the lid.
- **Not done here, by the quest's scope:** section 10's variants sheet, the creatures and Jobs.

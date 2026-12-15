# The range of human noses: a lookup

Looked up 2026-12-14 for the nose's rule sheet, the study `notes/skin/nose.md` section 9 says is owed ("Owed to the study"). Facts and measures only, in our own words and round numbers; no sentence, table or figure of any source is copied. It follows `notes/skin/nose-study-human.md` in form and does not repeat it.

**Marks.** `confirmed`: read in the source's own full text. `abstract`: only the abstract was read. `unconfirmed`: a search summary or one paper's retelling of another. `derived`: our own arithmetic on confirmed figures. Source keys (R1…) are in the table at the end. All lengths mm, angles degrees; "spread" is one standard deviation.

**How to read it.** Every measure here is continuous. Where a source reports means by group, the means are given only to show how far apart a mean can sit within the human range; no measure is a mark of a people, a sex or an age by itself, and any person takes any amount of each. Nothing here sorts noses into kinds of people.

**How it was read.** Each lookup by web search, then the source fetched with `curl` (Europe PMC's REST service for full texts and abstracts), one at a time.

---

## 1. Narrow to broad

**One 3D series across four regions of birth, about 650 adults** (R1 `confirmed`, Table 1 read): eight group means (four regions by two sexes), each with its spread.

| Measure | Lowest group mean | Highest group mean | Spread within a group |
|---|---|---|---|
| Width across the wings (al–al) | 30.9 | 45.4 | 1.9 to 3.0 |
| Width at the wings' creases (ac–ac) | 33.0 | 45.3 | 1.9 to 2.6 |
| Height, root to the strip's foot (n–sn) | 47.3 | 52.4 | 2.0 to 3.0 |
| Length of the back (n–prn) | 43.4 | 47.8 | 2.2 to 2.8 |
| Tip's stand-off from the face (sn–prn) | 14.4 | 17.6 | 1.0 to 1.4 |
| Nostril area, mm² | 45 | 70 | 4.8 to 10.4 |

- **Width moves; height hardly does.** Across the eight means the width spans 14.5 mm, nearly five spreads; the height spans 5, about two spreads (`derived`). So most of what makes a nose read narrow or broad is its width, with the height near constant.
- **Taking each group's mean ± 2 spreads,** the width across the wings runs from about 27 to about 51 over the series (`derived`), the tip's stand-off from about 12 to about 20.
- **The width-to-height index** from the same means runs from about 64 to about 88 (`derived`: 30.9 over 48.6, 45.4 over 51.3).
- **Width with climate:** the nostrils' width, more than the nose's whole, tracks warmth and absolute humidity across places of birth, weakly (R1 `confirmed`). Given only as the reason width is the measure that varies most; it predicts no one nose.
- Men's means run wider and longer in every measure (R1 `confirmed`); the groups overlap widely.
- **R1's two widths are its own landmarks:** its width at the creases (ac–ac) comes out 0.1 to 2.3 *wider* than its width across the wings (al–al) in every group, so its al–al is not the surgeon's widest point of the wing and the two cannot be subtracted to give flare. Both are read here as widths of the nose's base.
- **A wider international series agrees in kind:** Farkas and others 2005, measuring by caliper across many countries, found the width across the wings wider than its reference group in many groups and the height different in fewer (R2 `unconfirmed`, a review's retelling and a search summary; Farkas's own tables not reached, the journal is closed).
- **The spread within one series:** in 105 adults measured by caliper, the width-to-height index had a spread of about 8 (R4 `confirmed`); width across the wings 45 to 47 by age group, height 50 to 52 (R4 `confirmed`). R4 retells a range of 60 to 112 for the index from Porter's series (`unconfirmed`). So inside one series the index spans most of what the old cut points name.
- **The old index's cut points** (under 70 narrow, 70 to 85 medium, over 85 broad) and series' means from about 56 to 96 are already in `notes/skin/nose.md` section 5; R1's means, 64 to 88, sit inside them.

## 2. Thin skin, thick skin

The depths themselves are in `nose-study-human.md` sections 1 and 4 (tip cover 3.1 and 4.1 in two series; dermis at the bone-cartilage join 0.3, 0.5, 0.9 for thin, ordinary, thick). This section adds what each end of the range shows and hides.

- **Thick skin hides the frame and rounds the tip.** It conceals what the cartilages do, leaving a round tip without its points (search summary of a 2023 review, `unconfirmed`). In one CT series of operated noses, those judged poorest afterward had the thickest cover, 3.4 at the tip and 2.6 on the strip (`unconfirmed`, search summary).
- **What makes a cover thick is more than the dermis:** abundant fat under the skin, a pad of fat between the bends, and a dense or loose fibromuscular sheet (R3 `confirmed`). Thick oily skin goes with more scarring after surgery (R3 `confirmed`).
- **Thin skin shows everything,** including what a surgeon would rather hide: a graft along the outer leg shows under thin skin where thick skin would hide it (`unconfirmed`, search summary).
- **The same look from two causes** (R3 `confirmed`, retelling Kim and others): a full, round tip can come from large lower cartilages under a thin cover, or from a thick cover over ordinary cartilages. So skin thickness and the frame's size are two measures, and a round tip is a place on both.
- **A mm of skin at which a feature shows or hides:** `not found` again here; the earlier study sought it twice.

## 3. The tip's kinds

- **Bulbous (round, full):** from either large, outward-bowed lower cartilages under a thin cover, or a thick cover with fat under the skin and between the bends (R3 `confirmed`). Often with wide wings and wide bones beside it (R3 `confirmed`).
- **Broad or boxy, as the frame makes it:** the two middle legs parting by more than 30 degrees, or a bend's arc wider than 4 (`nose-study-human.md` section 4, S1, S2 `confirmed`); the bends 5 to 7 apart and over 6 reading broad (`nose.md` form 0). The boxy tip, square from below, is sorted in one scheme into three: the legs parting by more than 30 with a bend of 4 or less; a bend wider than 4 with the parting normal; both (`unconfirmed`, search summary of a surgical classification). So box is two measures of the frame, the parting and the bend's width.
- **Split (a notch between two points):** the two bends standing apart with thin tissue between, under thin skin, so each bend's edge shows and the skin dips between (`unconfirmed`, twice: a search summary and a clinic page). Narrowing the bends' parting sharpens the tip's two points into a pair of highlights (`unconfirmed`, search summary). In the rule sheet this is `tip_notch`; R3's thin-cover group agrees that the frame shows through thin skin. A split of the whole nose from birth is a separate, rare thing and is not taken here.
- **Pointed:** narrow bends close together under thin skin, which is the opposite end of the same three measures (bends' parting, bend's width, cover). No source read measures a pointed tip as a kind of its own (`not found`; no search aimed at it found a number).
- **Drooping, overhanging:** listed among the nose's variations of shape (search summary of the NIH Elements of Morphology anatomy page, already in the notes); it is the tip's angle with the lip (section 7) and the effect of age (section 9).

**What the tip's kinds come to:** four continuous measures, of which three are the frame's (the bends' parting, each bend's width, the pad between them) and one the skin's (the cover's thickness). None is a kind of its own.

## 4. The wings: flare and wall

**The wall's thickness.**

- **By caliper, inside to outside of the wing, 105 adults** (R4 `confirmed`, its Table 2 read): 6.9 at ages 18 to 30 (81 people), 7.7 at 31 to 50 (11), 8.3 at 51 to 70 (13), a stated spread of 0.2. The place on the wing is not stated. This is the notes' "7 to 8, a little thicker with age" series, now read in full.
- **The other series, 4.0 men and 3.5 women,** stays `unconfirmed` (the earlier study's search summary); not found again here.
- **Across people the wall thickens with the cover:** a thicker cover at the tip went with a wider tip and a thicker wing, by ultrasound in 110 people (S12 of the earlier study through a search summary, `unconfirmed` for the wing).
- **From front to back:** `not found`, three searches (wall, lobule thickness, a caliper series). What stands in for it is the frame's own step: the outer leg's lower edge stands 5, 7 and 11 to 13 above the rim from front to back (`nose.md` form 0), so the lobe under it, which is the wall with no cartilage, grows taller toward the back; and the flat beside the tip, where outer skin meets lining with nothing between, is the wall's thinnest point at the front (`nose-study-human.md` sections 5 and 6). Rule 3's "full behind, thin in front" agrees with both and stays a solved shape, not a looked-up one.
- **What the wall is made of** varies the wall: the bulk of the wing's dilator muscle and how far the rear muscle's insertion reaches, and the outer skin's thickness at the rim (`unconfirmed`, search summary of a review). So a fleshy wing and a thin one differ in muscle and skin, with no cartilage either way.

**Flare and base, two measures** (R5 `confirmed`, a review's text; earlier study S1, S2 `confirmed`):

- *Flare* is how far the wing bows outward above its crease with the cheek; *base width* is the distance between the two creases. A wide-looking nose can be either, or both, and the two are easily mistaken for each other. The flare limit read as ideal is 2 to 3 past the crease (S1, S2). By angle, one study takes 130 to 140 degrees as ideal and under 130 as flared (`unconfirmed`, search summary; what the angle is measured between was not read).
- **Flare in mm across people:** `not found`. R1's two widths cannot give it (section 1). The earlier study's derivation from S9, 5.5 to 7 a side between the widest point and the feet on the lip, is a different measure (widest less the feet, not less the creases).
- **The wing's own size, sorted in one scheme** (R5 `confirmed`, retelling Choi and others): flared; wide at the base; both; a thick wing wall (hypertrophy), alone or with either; a hanging wing. Another (R5, retelling Sun and others) sorts a large wing as too long, too tall, or both. So the wing has at least four measures of its own: flare, base width, wall thickness, and its length and height as a lobe.
- **Pinched:** the opposite of flared, a wing drawn in with a concave rim, from weak support at the rim (`unconfirmed`, search summary; R5 names a concave rim from below, retelling Totonchi). No measure found.

## 5. The nostril's shape and axis

- **The standing scheme:** seven types, I to VII, assigned by how far the nostril's long axis leans, after Topinard (1885) as Farkas and Lindsay modified it (R6 `abstract`; R7 `confirmed`). In the type order the axis turns from pointing along the nose toward the tip to lying across the face (the earlier notes' reading, `nose.md` form 8). **The angle for each type was not found,** sought three times: neither abstract gives it, and the 1983 paper is closed.
- **How widely the axis varies:** in 243 young adults the most common type differed by group from type II to type VI, each common type held by about half its group (R6 `abstract`). So across people the axis runs over most of the scheme, from near the nose's line to well across it. The scheme's types went with particular widths of the strip and of the wings' base (R6 `abstract`), so the axis's lean is tied to how broad the base is, not free of it.
- **Left and right differ:** in 1312 children and teenagers the two nostrils were of different types in 6.8%, and of visibly different sizes in 7.2% (R7 `confirmed`).
- **Shapes, a second scheme:** teardrop, heart, round and triangle, in young adults, each tied to the nose's shape and to the angles at the root and between strip and lip (R8 `abstract`; no numbers in it). In children, 42% teardrop, 39% triangle, 13% round, 6% four-sided (already in `nose.md` form 8).
- **The teardrop's point is at the front,** toward the tip, its long axis leaning inward (earlier study S2 `confirmed`).
- **Between the two axes:** 77 to 85 in one people (already in `nose.md` form 8, `unconfirmed`), so 38 to 43 a side against the plain nose's 25.

**For the measures:** `nostril_turn` 0 to 60 covers the axis's whole swing; `nostril_long` 1 to 2.5 covers round to long teardrop. No source gives the turn in degrees by type, so the range cannot be checked against a number beyond the 38 to 43 a side.

## 6. The strip in profile

- **The rule:** the nostril's long axis splits the gap between the wing's rim above and the strip's edge below, 1 to 2 to each (Gunter; earlier study S2, S8 `confirmed`; R5 `confirmed`), so 2 to 4 of the strip shows below the rim.
- **Six ways off it** (R5 `confirmed`, retelling Gunter): the rim pulled up; the rim hanging; the strip hanging; the strip drawn up; the strip hanging with the rim pulled up; the strip drawn up with the rim hanging. So how much strip shows is two measures, the rim's height above the axis and the strip's below it, and each can be high or low on its own. Two of the pairs read alike in profile and are often confused (R5).
- **How much strip shows across people, measured:** `not found`. Only the ideal (2 to 4) and its limits were found; no series gives the show in mm with a spread.

## 7. The profile's angles

**One series of 60 adults on profile X-rays** (R9 `confirmed`, Table 3 read), mean and spread, the two sexes' means given as a span:

| Angle | Between | Means | Spread |
|---|---|---|---|
| At the root (nasofrontal) | the brow's line down to the root, and the back's line | 134.7 to 137.3 | 6.5 to 7.6 |
| Above the tip (break) | the back's line and the line over the tip's upper slope | 13.2 to 13.3 | 2.1 to 2.2 |
| Strip to lip (nasolabial) | the strip's line and the upper lip's | 96.2 to 104.2 | 11.9 to 12.7 |
| The back against the face (nasofacial) | the brow-to-chin line and the back's line | 36.3 to 37.5 | 3.3 to 4.3 |
| The back against the chin (nasomental) | the back's line and the line from tip to chin | 121.8 to 123.4 | 5.0 to 6.1 |
| The back against level (projection) | level and the back's line | 122.8 to 123.6 | 4.9 to 5.8 |
| Nose height, root to strip's foot | (mm, on X-ray) | 60.4 to 62.6 | 4.5 to 5.6 |
| Tip's reach forward of the face's upright line | (mm) | 23.0 to 24.5 | 4.6 to 4.8 |

- **The strip-to-lip angle is the loosest of the nose's angles,** a spread of about 12 against 2 to 8 for the rest (`derived` from R9). Taking mean ± 2 spreads it runs from about 70 to about 130 (`derived`). The earlier notes' series means, 91 to 117, all sit inside that.
- **The root's angle,** ± 2 spreads, runs about 120 to 150 (`derived`), matching the notes' 102 to 152 across people.
- **The break above the tip is small and steady,** 13 ± 2, so most noses fall between about 9 and 17 (`derived`).
- **Where the nose and lip angle turns with the tip:** the strip-to-lip angle is the measure `nose_turn` reads with the lip's own line (`nose.md` form 6). ± 2 of R9's spreads is about ± 25 degrees, a span of 50, which is the span of `nose_turn`'s range, -20 to 30 (`derived`; that one degree of `nose_turn` moves the angle by one degree is our assumption, not checked on the skull).

## 8. The back's line

- **Scooped, straight and humped are scored as one scale in the largest series found:** in about 6,000 adults of mixed ancestry, one rater scored seven nose features from photographs, each on a few ordered steps: breadth at the root, at the bridge and across the wings, the strip's lean, the reach, the back's profile and the tip's shape. Each showed wide variation; the shares on each step are in the supplement and were not read (R10 `confirmed` for the scoring, shares `not found`).
- **The features are linked but separate:** different genetic regions went with the wings' breadth (two) and with the bridge's breadth (one) and the strip's lean (one); every nose feature was correlated with the others and with ancestry to some degree, the reach most (R10 `confirmed`). So a back's line, a width and a tip are drawn as separate measures that tend to move together, which is how `nose.md` section 5 has them.
- **How often each line occurs:** one series of 201 people, retold in R4, found a scooped back on 7% to 55% of its three subgroups and a hump on 36% of one (R4 `confirmed` as a retelling; the original, Ofodile and others, not read; `unconfirmed`). In people seeking surgery a hump is the commonest complaint, near 60% (`unconfirmed`, search summary), which says nothing of the general rate. **A general rate for each line: `not found`,** two searches.
- **Where a hump stands:** at or about the bones' end, where bone gives way to cartilage, and where the cover is thinnest (2.1 to 3; `nose-study-human.md` section 1, `nose.md` form 3), so a small step of the frame shows here first.
- **Which line is liked** varies by place and person (`unconfirmed`, search summary of a review); recorded only because surgical "ideals" in other sources lean on it, and no ideal is taken as a measure here.

`nose_line` -1 to 1 with `nose_hump_at` 0.15 to 0.85 is the scale R10 scores; no source read gives its steps in mm, so the range is not checked by a number.

## 9. What age does

**One 3D series of 192 adult women in three age bands, 20–39, 40–59, 60–79** (R11 `confirmed`, Table 1 read), mean ± spread:

| Measure | 20–39 | 40–59 | 60–79 |
|---|---|---|---|
| Width across the wings | 39.6 ± 2.3 | 40.5 ± 2.6 | 43.8 ± 2.8 |
| Height, root to strip's foot | 51.9 ± 2.7 | 51.3 ± 2.9 | 52.0 ± 3.3 |
| Root's angle (brow line to back) | 145.6 ± 5.0 | 146.6 ± 4.8 | 148.1 ± 4.9 |
| Back against the face | 29.1 ± 3.0 | 28.4 ± 3.0 | 27.8 ± 2.9 |
| Back against the chin | 135.0 ± 4.5 | 136.7 ± 4.9 | 137.5 ± 4.5 |
| Strip to lip | 108.3 ± 8.8 | 109.2 ± 8.0 | 108.3 ± 8.4 |
| Lip's groove, strip's foot to lip's edge | 12.9 ± 2.1 | 15.2 ± 1.6 | 15.5 ± 2.0 |

- **The nose widens with age** by about 4 across the wings, most of it after 60; its height does not change (R11 `confirmed`).
- **It stands off the face a little less:** the back lies closer to the face's line and the root's angle opens, by 1 to 2.5 degrees (R11 `confirmed`). Our reading, not the source's: a tip coming down and the root filling.
- **The strip-to-lip angle held** in R11, though the lip's groove grew by 2.5, so the lip under the nose lengthens while the angle there stays (R11 `confirmed`).
- **The wing's wall thickens:** 6.9 → 7.7 → 8.3 across the same three bands in R4 (`confirmed`, small older groups). In R4 the width across the wings rose 45 → 46 → 47, and the tip's reach and the nostril's diameter rose too (R4 `confirmed`).
- **The cover thickens with age** at the bones' end, above the tip and at the tip in one CT series of 200, while an ultrasound series found no change (`nose-study-human.md` section 1; the CT `unconfirmed`).
- **The nose keeps growing through adult life** in every length, in volume and in surface, in 859 people aged 4 to 73; the tip's angle narrows with age; the back's convexity and the wing's slope show no steady change with age (R13 `abstract`). Men's increments ran larger. Against R11's flat height in women this says the growth is in width, reach and the parts below the root more than in the root-to-strip height; the two disagree on height and both stand.
- **Under the strip, the bone changes:** on 93 CT scans the strip-to-lip angle tended to close with age, from remodeling of the nose's spine, which was single, split or double (R12 `confirmed` for the direction; its angles are only in a figure and were not read). R11 found the angle held in women. Both stand.
- **Not found with a number:** the tip's droop as a distance, the strip's lengthening, the wing's lobe sagging. The direction of each is the surgeons' common account (tip comes down and back, wings hang), `unconfirmed`, not looked up by number here.

**For the measures:** age moves `nose_w` up (about +4 over adult life, a tenth of the width), `nose_turn` down (tip down), `nose_tip` uncertain (the reach grows in mm in R4 and R13 while the back's angle to the face closes in R11), the wing's wall up (about +1.4), and leaves the height. No one of these marks an age by itself.

## 10. Soft-tissue depth at the side wall and beside the wing

- **The side wall over the jaw's upward process: `not found`,** four searches across the two studies (forensic tables, the sidewall by name, the bone's process by name). No forensic table read samples it: they go from the midline straight out to the rim under the eye and the canine fossa (R14 `confirmed`; the earlier study's S23). The nearest midline neighbor, the bones' end, is 2.8 in women and 3.4 in men here, thickening with age from 2.8 to 3.4 (R14 `confirmed`). The notes' start value of 3 beside the bones stands, and nothing contradicts it.
- **The cheek beside and below the wing, over the canine fossa** (the bone's hollow beside the opening, below the eye's rim): 13.6 ± 2.9 in women and 14.5 ± 3.2 in men, ranging 5 to 23, on CT in 300 adults (R14 `confirmed`, Table 3). It thickens with age, about 12.8 at 18 to 25, 14.1 at 26 to 45, 14.6 past 46 (R14 `confirmed`, Table 4). The right side's youngest mean is printed as 1.72 beside a median of 12.3 and a least value of 5.3, so it is a misprint; the left side's 12.8 is the value used, and no number is put in its place.
- **The rim under the eye:** 5.3 men, 5.9 women, one of the few points where women's cover is thicker, rising from 4.7 to 6.4 with age (R14 `confirmed`).
- **Under the nose for comparison:** the lip's groove, from the spine's base down, 16.1 men and 12.9 women, thinning with age, from 15.9 to 13.6 (R14 `confirmed`).

**What this means for the join (rule 5):** the notes hold 10 beside the wing (the pooled table) and the flat proof used 8. The canine fossa, a hollow a little lateral and below, holds 13 to 14.5. So the depth rises from the wing's crease outward into the cheek, from about 10 at the crease to about 14 in the hollow, and the proof's 8 is at the thin end of anything measured. Where the crease's own point lies against the fossa was not measured by any source read (`derived` from the two tables, which use different landmarks; not a measured gradient).

---

## Not found, sought twice or more

- **The wing's wall from front to back** (three searches; with the earlier study's tries, five). Only one place-less caliper figure per person exists in what was read.
- **Soft-tissue depth over the side wall** (four searches across the two studies). Forensic tables skip from the midline to the eye's rim and the canine fossa.
- **The angle of each of the seven nostril types** (three searches; the 1983 paper is closed).
- **A general rate of scooped, straight and humped backs** (two searches; R10's shares are in its supplement, not read).
- **Flare in mm across people,** as distinct from the 2 to 3 ideal (two searches, and R1's landmarks cannot give it).
- **A mm of skin at which a feature shows or hides** (twice in the earlier study, again here).
- **How much strip shows below the rim, measured across people with a spread** (twice in the earlier study, again here).
- **Age as distances:** the tip's droop, the strip's lengthening, the lobe's sag (one search aimed at them; R11, R12 and R13 give widths and angles only).
- **A pointed tip as a measured kind** (two searches on tip kinds; none gives one).

## The range against section 5's measures

Shares of `U` are converted at `U` = 180 mm (`psmm`, at the head of `nose.md`). "Kept" means the study gives no reason to change the range written in section 5.

| Measure | Section 5's range (plain) | Range the study supports | Source |
|---|---|---|---|
| `nose_w` | 0.08 to 0.36 (0.19, 34.2 mm) | 27 to 51 mm, so 0.15 to 0.28; with age about +4 mm (+0.02) | R1 (`derived`, mean ± 2 spreads), R11, R4 |
| the index (width over height × 100) | plain 73 | group means 64 to 88; within one series a spread of about 8 | R1 (`derived`), R4 |
| `nose_at`, `nose_slide` | 0 to 1; -0.05 to 0.05 | kept; height is the steadiest measure, 47 to 52 mm across group means, and does not change with adult age in R11 | R1, R11 |
| `nose_tip` | 0.02 to 0.2 (0.15) | kept; not comparable as written. The tip stands 14 to 18 mm off the strip's foot (group means, R1) and 23 to 24.5 ± 4.7 forward of the root's upright line (R9); it grows in mm with age (R4, R13) | R1, R9, R4, R13 |
| `nose_root`, `nose_root_at`, `nose_root_w` | as written | kept; no new number. The root's angle is 135 to 137 ± 7 (R9), opening by about 2.5 with age (R11) | R9, R11 |
| `nose_line`, `nose_hump_at` | -1 to 1; 0.15 to 0.85 | kept; scored as a scale in R10, no mm; a hump stands at the bones' end | R10; `nose-study-human.md` |
| `nose_ridge`, `nose_fair`, `nose_crook`, `nose_lean`, `nose_deep` | as written | kept; not sought | none |
| `nose_tip_w` | 0.03 to 0.2 (0.065) | kept; no width of the tip in mm found. It is the place on three frame measures (bends' parting, bend's width, pad) and the cover | R3; `nose-study-human.md` |
| `nose_point` | 0 to 1 | kept; no measured kind | none |
| `nose_turn` | -20 to 30 (6) | the strip-to-lip angle is 96 to 104 ± 12, so ± 25 degrees about the mean, the same span as the range; closing a little with age in one series, held in another | R9 (`derived`), R11, R12 |
| `nose_wing` | 0 to 0.04 (0.018, 3.2 mm) | the flare ideal 2 to 3 mm is 0.011 to 0.017; a flared wing is past it, no upper figure found (taking `nose_wing` as flare is our assumption) | earlier study S1, S2; R5 |
| `nostril` | 0.015 to 0.07 (0.045) | kept; nostril area 45 to 70 mm² by group means, no width with a spread found here; widens with age | R1, R4 |
| `nostril_long` | 1 to 2.5 (1.5) | kept; round to teardrop, no ratio found | R8, R6 |
| `nostril_turn` | 0 to 60 (25) | kept; the axis runs over most of the seven types across people; 38 to 43 a side in one people (`unconfirmed`); per type `not found` | R6, R7; `nose.md` form 8 |
| `nostril_hook`, `nostril_at`, `nose_dome`, `nose_cleft`, `nose_pad` | as written | creatures' measures, held at or near 0 on a person; not sought | none |
| `wing_crease`, `wing_above` | 0 to 1 | kept; no number. The wing's own size has four measures (flare, base, wall, lobe's length and height), of which these two are the creases | R5 |
| `tip_notch` | 0 to 1 (0) | kept; a split tip is bends apart under thin skin, no number | search summaries, R3 |
| `nose_groove` | 0 to 1 (0) | kept; not sought | none |
| `nose_thick` | 0.6 to 1.6 (1) | about 0.55 to 1.55 of a tip cover of 3.6, from two series' tip covers ± 2 spreads (3.1 ± 0.6 and 4.1 ± 0.7, so 1.9 to 5.5 mm); the cover thickens with age in one series | `derived` from the earlier study's S11, S12 |
| the wing's thinnest wall (added in section 9) | 2.6 × `nose_thick` | kept; the flat beside the tip, skin on lining, has no measured thickness | earlier study S17 |
| the wing's full wall (solved, rule 3) | 5.3 on the plain person | one caliper series 6.9 at 18 to 30 rising to 8.3 past 50; another 3.5 to 4.0 (`unconfirmed`); 5.3 lies between, nearer the thin series | R4 |
| `dome_gap` (frame) | 0.02 to 0.05 (0.03, 5.5 mm) | kept; 5 to 7 mm in form 0 is 0.028 to 0.039; over 6 (0.033) reads broad; boxy is the parting over 30 or a bend over 4 | `nose.md` form 0; search summary |
| `nose_spine`, `nose_spine_up` (frame) | as written | kept; the spine comes single, split or double, and changes with age | R12 |
| the join's depths (rule 5) | 13.5 under the nose, 8 on the cheek beside the wing | lip's groove 12.9 to 16.1 ± 2 to 3; canine fossa beside and below the wing 13.6 to 14.5 ± 3 | R14 |

**Which of the five rules this bears on.**

- *Rule 1, cover:* `nose_thick`'s range is borne out by the two tip series; the bones' end at 2.8 to 3.4 (R14) supports the 3 written there, thickening with age.
- *Rule 3, body:* the wall solved at 5.3 sits between the two measured series, and the widths it is solved from run 27 to 51 mm, so at the ends of the range the solved wall should be checked against 3.5 and 8.3. Its front-to-back shape stays solved, not looked up.
- *Rule 5, join:* the cheek beside the wing is the one number the study argues against. The proof's 8 is below the pooled 10, and the canine fossa just outside holds 13 to 14.5. The depth is likely to rise outward from the crease. The lip under the nose (13.5) is borne out.
- *Rule 4, fold:* only in shape; real openings are teardrops pointed at the front, as the proof's readings already said, with no number to set the point by.
- *Rule 2, reach:* nothing found. The side wall's depth, the one number that would test the reach of 14, was not found.

## Sources

| Key | Source | URL | License as stated | Read |
|---|---|---|---|---|
| R1 | Zaidi and others. Investigating the case of human nose shape and climate adaptation. PLoS Genet 2017 | europepmc.org/article/PMC/PMC5354252 | CC BY 4.0 | full text; Table 1 read |
| R2 | McKnight, Momoh, Bullocks. Variations of structural components: specific intercultural differences in facial morphology, skin type, and structures. Semin Plast Surg 2009 | pmc.ncbi.nlm.nih.gov/articles/PMC2884921 | © Thieme, no open license; facts only | text searched for nose lines; a review, no numbers of its own |
| R3 | Cui, Zheng, Sharjeel and others. The role of skin and soft-tissue excision in the management of the bulbous nasal tip in Asian rhinoplasty. Aesthet Surg J Open Forum 2025 | pmc.ncbi.nlm.nih.gov/articles/PMC12378440 | CC BY 4.0 | full text, searched for its anatomy |
| R4 | Jimoh, Alabi, Kayode, Salihu and others. Rhinometry: spectrum of nasal profile among Nigerian Africans. Braz J Otorhinolaryngol 2015 | pmc.ncbi.nlm.nih.gov/articles/PMC9444530 | CC BY 4.0 | full text and Table 2 |
| R5 | Yan, Wang, Deng. Classification of alar abnormalities and the relevant treatments. J Cent South Univ Med Sci 2022 | pmc.ncbi.nlm.nih.gov/articles/PMC10930485 | none stated beyond the journal's copyright; facts only | abstract in English and the Chinese text's schemes |
| R6 | Farkas, Hreczko, Deutsch. Objective assessment of standard nostril types, a morphometric study. Ann Plast Surg 1983;11:381 | Europe PMC record | none stated; not open; facts only | abstract |
| R7 | Farkas, Cheung. Nostril asymmetry: microform of cleft lip palate? Cleft Palate J 1979;16(4) | cleftpalatejournal.pitt.edu (article 800) | none stated; archive copy; facts only | full, the PDF's text |
| R8 | Etöz, Etöz, Ercan. Nasal shapes and related differences in nostril forms: a morphometric analysis in young adults. J Craniofac Surg 2008 | PMID 18812872 | none stated; not open; facts only | abstract |
| R9 | Aljabaa and others. Lateral cephalometric analysis of the nasal morphology among Saudi adults. Clin Cosmet Investig Dent 2019;11:9 | europepmc.org/article/PMC/PMC6338237 | CC BY-NC 3.0; facts only | full text; Tables 1 and 3 read |
| R10 | Adhikari and others. A genome-wide association scan implicates DCHS2, RUNX2, GLI3, PAX1 and EDAR in human facial variation. Nat Commun 2016 | pmc.ncbi.nlm.nih.gov/articles/PMC4874031 | CC BY 4.0 | main text searched for its nose scoring; supplement not read |
| R11 | Kwon, Choi and others. Three-dimensional photogrammetric study on age-related facial characteristics in Korean females. Ann Dermatol 2021 | europepmc.org/article/PMC/PMC7875215 | CC BY-NC 4.0; facts only | full text; Table 1 read |
| R12 | de Paula, Freire and others. Age-related changes in the nasolabial angle and anterior nasal spine: a three-dimensional morphometric study using skull CT scans. Cureus 2026 | europepmc.org/article/PMC/PMC13110843 | CC BY 4.0 | full text searched; angles in a figure, not read |
| R13 | Sforza and others. Age- and sex-related changes in the normal human external nose. Forensic Sci Int 2011 | PMID 20729017 | none stated; not open; facts only | abstract |
| R14 | Sultanova, Bayramov and others. Facial soft tissue thicknesses of Azerbaijan adult population: CT study. PLoS One 2026 | pmc.ncbi.nlm.nih.gov/articles/PMC13241017 | CC BY 4.0 | full text; Tables 1, 3 and 4 read |

**Through search summaries only, `unconfirmed`, each marked where used:** thick skin hiding the frame and the 3.4 and 2.6 covers of poor results; a graft showing under thin skin; the boxy tip's three types; the split tip's cause; the wing's wall made of muscle bulk and rim skin; the flare angle of 130 to 140; the pinched wing; a hump's rate among people seeking surgery; which back's line is liked; Farkas 2005's findings.

**Opened and not used:** Truong and others 2021 (Angle Orthod, PMC8032292), on the wings widening after the jaw is widened in children, no wall thickness; Jomah, Elsafi and others' CT of nasal skin in 60 adults (the earlier notes' Jomah 2019) (PMC6908396, CC BY-NC-ND), whose midline depths `nose.md` form 1 already holds. The downloaded copies were kept only in the ignored `scratch/nose-range/` while reading and removed after; no copy of any source is kept.

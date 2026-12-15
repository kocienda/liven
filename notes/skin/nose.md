# The nose's skin: rule sheet

Step R3 of `notes/skin-run.md`, written on 2026-12-14 to the template in `notes/skin/README.md`, on the pattern of `notes/skin/eye.md` and `notes/skin/brow.md`. Nothing is drawn by this step, and nothing in `reels/props/skull.toml` is changed by it.

Lengths are given two ways, as in the other sheets: in mm on a real adult head, as looked up, and in the skull's own rulers, the skull's unit (`U`, its length, 200 px on the plain skull) and one mm, `psmm` = `U / 180`. A place read off the skull is written `[x, y, z]` in mm in the member's own space, x to our right, y up, z toward the viewer, from the middle of the skull, on the plain person with `muscles = 2`, `eye_bare = 1` and `brow_skin = 1`; each was read by a `frame` formula on a scratch copy and `liven trace` (`scratch/nose-rules/probe.sh`, outside the tree's record), or by `liven measure`. A number with no source beside it in sections 3 and 4 is from the sources of section 11; where a number could not be found the entry says "not found", and section 11 lists it.

## 1. What it is, and where it ends

The nose's skin is the skin of the middle of the face between the eyes and down to the upper lip: the root, where the forehead turns into the nose; the bridge's back, bone above and cartilage below; the two side walls, which run back from the bridge to the eye's inner corner and the cheek; the tip; the two wings and the crease behind each; the two nostrils with the strip between them and the sill under each. Over the bone it is thin skin held close, thinnest where the bones end; over the tip and the wings it is thick skin on cartilage and fat with nothing but air behind. So the upper half is a cover and the lower half is a form of its own.

The skull already has a nose, built in `#muscle-nose-ears` and `#muscle-features` (6) as one form colored as cartilage on bare bone. It is neither cartilage nor skin: its width, its tip and its bridge were ruled against photographs, which show skin, and nothing under it is modeled. **By the user's word (2026-12-14) the nose is built from the inside out:** the bone is corrected, the cartilages are modeled as they are, and only then is skin laid over them as one surface. Section 3 opens with that frame, and section 9 says what becomes of the existing form.

**Borders.** Each is a line placed from the skull. Two are built and are taken as they stand; two are set here.

| Border | Where it runs | Placed from | On the real bone | Shared with |
|---|---|---|---|---|
| Upper, across the root | from one eye's upper inner border across the middle line to the other's | the brow's lower border between the eyes, `bwBp(j)` for `j` from 41 to 48 and its mirror (the curve `bwrt`), from `bwS41` at [19.5, 3.0, 88.5] through [10.5, 0.6, 93.2] and [5.3, 0.4, 97.8] to `bwroot` at [0, 0.4, 100.0]. **Built by B2**, and taken as it stands | across the nasal bones a little below where they meet the forehead's bone, at the soft root's deepest place, and out each side over the upper jaw's upright process to the orbit's upper inner rim. On this skull it is 12.6 mm below the face's own origin (`fP(0, 0)`, y 13.0) and 4.5 mm above the eyes' line (y -4.1) | brow (B2) |
| Inner, of each eye | down the orbit's inner rim, from above the inner corner to below it | the eye's inner border, `psout(r)` for `r` from 0.417 to 0.583 (`a` from 150 round through 180 to 210): [19.2, 2.8, 87.5], [15.5, -4.1, 80.4] at the rim's inner corner `ecI`, [19.0, -12.8, 80.8]. **Built by B1**, and taken as it stands, but for its depth (below) | the orbit's inner rim, the crest of the upper jaw's upright process before the tear sac's hollow | eye (B1) |
| Outer, down each side | from the eye's border at `a` = 210 down the face beside the nose to behind the wing's foot | **set here**: through `psout(0.583)`, the pincher's rise `nzNO(s)` at [17.8, -19.8, 79.6] and the flarer's rise `nzDO(s)` at [22.4, -35.7, 83.3], then round behind the wing to under its foot | down the upper jaw's front beside the opening's rim, 6 mm outside it at the bones' end and 11 mm outside it at its widest (the opening's half width is 11.7), to the hollow above the eye tooth beside the opening's lower corner | cheek (R4) |
| Lower | from behind one wing's foot, under both sills and the foot of the strip between the nostrils, to behind the other's | **set here**: the upper edge of the upper lip's body (`lip-upper-body`), which reaches `lAb` (13.5 mm) above the red lip, to y -48.5 on the middle line; the wing's lobe ends at y -46.2 | the upper jaw's front just under the opening's lower rim, where the nose's spine stands (an anchor to add, section 2) | mouth (R5) |

Four things about these lines.

- **The upper border as built stands 6 mm ahead of the existing nose.** `bwroot` is the back of the nose's form at its root, `nzP(nzur, nzh0, 0)` at [0, 1.0, 94.0], stood 6 mm (`bsd`) out from the braincase's middle. So where the brow ends, its skin is at z 100.0 and the form's back at z 94.0. The nose's skin has to make up that step (section 9).
- **The root's bone shows just outside the brow's border.** B2 left the braincase showing at [17.8, 0.4, 87.7] and its mirror (about [19.8, 0.5, 97.3] px), in every setting: just under `bwS41`, between the brow's border and the eye's still skin at `a` = 150. The existing nose is 7.7 mm half across at its root, so it does not reach there. The nose's skin covers it: its side wall runs out to both neighbors' borders and laps them.
- **The eye's inner border lies in the bone.** B1 left the still skin's outer edge in the bone (`psol`) all round, with no neighbor to meet; at the inner corner it is at the rim's own corner, `ecI`. B2 stood that edge out under the brow while the brow's skin draws, and lapped the brow over it. The same is needed along the inner border for the nose, behind the nose's own switch, with the default leaving the eye as approved. The line is met as it stands; its depth is not. That is question 4 of section 12.
- **The socket is set back, so the side wall is deep.** Since B2 (`orbit_set`, `orbit_set_in`) the inner corner `cnC` is at [21.7, -5.2, 79.4] and the nose's side wall at the same height is at [5.8, -2.2, 91.2]: the wall stands 12 mm ahead of the corner, 16 mm to its inside. The bone between them, the pier, falls from z 84.1 at 7.7 mm out to z 79.0 at 13.5 mm out. That slope is the nose's side wall and this part's, not the eye's.

Every border lies on bone. None crosses the nose's opening.

## 2. Anchors

Everything the part reads. All are in `reels/props/skull.toml` today unless the last column says "to add".

| What | Name in `reels/props/skull.toml` | What the part takes from it |
|---|---|---|
| The rulers | `U`, `psmm`, `qor` | every length |
| The face's frame and surface | `fu`, `fv`, `fOut`, `fAl`, `fP(u, a)`, `fS(u, a, h, s)`, `fR(u, a)`, `fvt(u)`; mesh `face` | the bone under the side walls and the base; "off the roof" and "along the face" |
| A place by the face's frame | `nzP(u, h, xx)` | every place of the nose written along the face, off its roof and to the side |
| The nose's bones | `un` (their length along the face, `nasal` of `Lm`: 30.0 mm), `nose_h` (the ridge's height, 6.3 mm); mesh `nasal-bones` | the bony bridge; where bone ends and cartilage begins, at [0, -16.9, 93.3] on the ridge |
| The nose's opening | `nwh` (its half width, 11.7 mm), `nol` (its length, 22.7 mm); meshes `nose-opening`, `nose-dark`, `nose-socket`; params `nose_open`, `nose_dark`, `holes` | the hole the soft nose stands over; its rim, which the side borders stand outside |
| The nose's spine | **added in B3a** as `nsP`: on the middle line at the opening's lower rim, `nzP(un + nol, 0, 0)` at [0, -39.7, 88.9], with a length forward and a tilt as bone measures (`nose_spine`, `nose_spine_up`), the upper jaw's | the foot of the strip between the nostrils; what the bone says of the tip's direction (section 3, form 4) |
| The nose's form: its axis, sections and surface | `nzA0`, `nzAa`, `nzAb`, `nzAk`, `nzA1`, `nzd0`, `nzF0`, `nzfk`; `nzra(g, a)`, `nzea(x, a)`, `nzS(g, ang, s, k)`, `nzhh(g)`, `nzwt(g)`, `nzwb(g)`, `nzzb(g)`; mesh `nose` | the outer nose's measured outline, which the frame is sized inside and the skin is checked against (section 9) |
| The root | `nzur` (12.0 mm down the bones), `nzh0` (8.5 mm off the roof), `nzA0` | where the form begins: its back at [0, 1.0, 94.0], 2.1 mm off the bones' ridge |
| The tip and the end | `nzu`, `nzh` (27.0 mm off the roof), `nzrt` (the tip's radius, 6.4 mm), `nzLe` (the end's stretch, 9.0 mm) | the tip's foremost place at [0, -36.6, 115.6], the end at [0, -41.0, 112.2] |
| The wings | `nzw` (half the width across them, 17.1 mm), `nzwf`, `nzlw`, `nzlh`, `nzld`, `nzlx`, `nzlB(s)`, `nzlT(s)`; meshes `nose-lobe-r`, `nose-lobe-l`, `nose-wing-$n`; region `nose-wing-carried-$n` | each wing's lobe, 13 mm across, 16 long and 18 deep, from [10.5, -46.2, 95.9] at its foot up to [4.5, -30.1, 93.5]; the crease is where it meets the form |
| The nostrils | `nzn` (8.1 mm across), `nzNl` (half its length, 6.1 mm), `nzNc(s)`, `nzNd(s)`, `nzNf(s)`, `nzNe(s, k)`; meshes `nostril-r`, `nostril-l`; parts `nostril-part-r`, `nostril-part-l` | each nostril, its middle at [7.4, -44.2, 100.4], and the part that carries it and its wing |
| What moves a wing | `nzNs(s, di, na, la)`, `nzwr(s, di, na, la)`; pulls `dilator_naris`, `nasalis`, `levator_alae` and their `_r` and `_l` | section 8 |
| The nose's muscles | `nzDO(s)`, `nzNO(s)`, `nzLO(s)`, `nzG`; meshes `dilator-$n`, `nasalis`, `levator-alae-$n`, `procerus`; parts `la-o`, `la-m`, `la-p`, `la-e` | where the outer border runs; what lies under the side wall's skin and must not print through it |
| A muzzle's end | `nzdm` (`nose_dome`), `nzpr`, `kpad`; meshes `nose-pad`, `nose-cleft` | a creature's pad, its cleft and its wing as a boss (section 6) |
| The brow's border | `bwBp(j)`, `bwrt(w)`, `bwS41`, `bwroot`, `bsd`, `bslap`; mesh `brow-skin` | the upper border, as B2 built it |
| The eye's border | `psout(r)`, `psrimp(r)`, `ecI`, `cnC`, `psol`; meshes `still-skin-r`, `still-skin-l` | the inner border, as B1 built it |
| The upper lip's body | `lAb`, `lbU(a)`, `lbV(a)`; mesh `lip-upper-body`; `lip_groove`, `lip_split`, `lip_plate` | the lower border; the groove that runs on from the strip between the nostrils |
| Where skin is held | `skin_points`: the nose's bridge held; the nostril's wings free | section 8 |
| Skin's depth at each of this part's places | none; **to add** as `let`s in mm: the table of section 3, form 1 | every form's stand-off from bone |

**Three readings of the bone that a rule depends on.**

- *The whole is right and its split is not.* From the face's origin to the opening's lower rim is 52.7 mm, against about 50 to 53 on a real skull. But the skull's nasal bones are 30 mm long against a looked-up 21 to 26, and its opening 22.7 mm long against 28 to 36. So the bones' end stands about 8 mm lower than a real one.
- *The bones do not follow the bridge.* The ridge of the skull's nasal bones runs nearly upright, from z 91.9 at the root to z 93.3 at their end, while the form's back runs forward from z 94.0 to about z 106 over the same stretch. So at the bones' end the form's back stands about 12 mm off the bone, where the looked-up depth is 3. On a real skull the bones lean forward along the bridge and the soft back continues their line.
- *The opening against the width.* The plain nose is 34.2 mm across its wings over an opening 23.4 mm wide, 1.46 times. The old rule of thumb is five thirds; one measured series reads 1.65 with so weak a tie between the two that its authors would not predict one from the other. The six people's castings keep `nose_open` at 0.63 to 0.70 of `nose_w`, as the method notes set it.

The first two are faults of the bone under the nose, not of the nose. By the user's answer to question 2 of section 12 the bone is reopened and both are corrected in B3a.

## 3. Forms

Twelve forms of the skin, after the frame under it, form 0. The first nine are everyone's; 10 to 12 are creatures', each a measure every head has and a person holds at or near 0.

**0. The frame under the skin, built first.** What the skin lies on, each piece modeled at its looked-up size before any skin is drawn. Sizes are adult means from cadaver, CT and surgical series, mm; where series differ both ends are given.

- *The nasal bones.* 24 to 26 long in four series and 21 to 23 in a fifth; each about 9 wide; about 7 thick at the root thinning to about 2. In profile they are angled, an S, in 88% of one series and straight in the rest, and they lean forward along the bridge. The opening under them is 28 to 30 high in one series and 33 to 36 in another, about 17 wide at its top and 24 to 26 at its widest.
- *The nose's spine.* It stands about 5.6 forward of the opening's rim in profile, from under 3 to over 9, and is about 5.7 wide. The middle wall's rear corner sits about 5 behind its tip. Its direction as a number was not found.
- *The middle wall.* A plate 1.2 to 2 thick along its back edge and up to 3 at its base. Its back edge is 25 to 30 long, a quarter of it under the bones; its front edge, down to the spine, is about 24 long and bows forward by about 4.
- *The upper side cartilages, two.* Each a triangle 20 to 21 long, about 13 wide and 1.3 thick, its base on the middle wall and its point toward the opening's rim, convex on 80%. It runs under the bones by about 7 on the middle line and 3 at the sides. It is one piece with the middle wall for its upper four fifths, about 16, and free for the last fifth. Its outer edge is tied to the upper jaw by a ligament.
- *The lower cartilages, two,* each a strip bent in a U.
  - *The outer leg:* 17 to 23 long, 8 to 11.5 wide at its middle, 0.5 to 0.9 thick, convex on most people. Its long way makes about 36 degrees with the middle line, 32 to 40 on two thirds of people. Its lower edge is not the nostril's rim: it stands about 5 above the rim in front, 7 at the middle and 11 to 13 at the back. It stops short of the opening's rim; one or two grains of cartilage about 3 by 2 bridge the gap on most people by three series, though one study of tissue found almost none.
  - *The bend and the middle leg:* the middle leg is 7 to 8 long and about 4 wide. The two bends' highest points stand 5 to 7 apart; over 6 reads as a broad tip. The two middle legs part at 30 to 39 degrees.
  - *The inner leg:* 6 to 13 long by series, about 3 wide, ending in a foot that flares; the two feet stand up to 11 apart.
  - The upper side cartilage's lower edge lies under the outer leg's upper edge.
- *The pad between the bends.* Fat 1.5 to 3 thick, there on 94% of one series. Where it is thin or absent and the skin is thin, the two bends show as two points with a groove between (line 8).
- *The tip over the middle wall.* The bends stand 6 to 8 ahead of the middle wall's front corner by surgeons' figures; no measured norm was found.
- *The wing's lobe.* No cartilage of its own: skin woven with muscle through to the rim, with a little fat, by three series read as abstracts.

**1. The cover, and its depths.** The part's skin over bone and cartilage wherever nothing else is said.

Skin's outer face to bone, adult means, mm, from the pooled table of 2023 unless said. The third column is what the part is written at.

| Place | Looked up | Written |
|---|---|---|
| The root, at its deepest (bone to skin) | 6.0, spread 1.5 | 6, which is what B2's border already stands at over the form |
| Half way down the bones | 4.5, spread 1.5 | 4.5 |
| The bones' end | 3.0, spread 1.0 | 3 |
| Under the nose, bone to where the strip meets the lip | 13.5, spread 3.5 | 13.5 |
| The middle of the upper lip's groove | 11.5, spread 2.5 | the mouth's (R5); named for the border |
| Beside the wing, where it meets the cheek | 10.0, spread 3.0 | 10 |
| The side wall over bone, and at the eye's inner corner | not found | read on photographs and on the skull in B3; start at 3 beside the bones, 2.5 at the eye's border |

The skin itself, by CT in one series of 60: about 4 mm at the root, 1.9 at the bones' end, where it is thinnest of the whole nose, and 3.3 at the tip and on the strip between the nostrils. So a hump or a dent of the bridge shows most at the bones' end, and a tip's cartilages show least under a thick tip. Thickness on the wing and just above the tip was not found.

**2. The root.** The saddle between the eyes where the forehead's line turns into the nose's.
- *Under it:* the nasal bones' upper ends and the one between the brows (`procerus`).
- *Where:* from the upper border down to about the eyes' line. Its deepest place in profile is the border itself.
- *Size:* the angle there, forehead's line to nose's line, is about 125 to 134 degrees in men and 136 to 139 in women in two series, from about 102 to 152 across people. The deepest place lies 9 to 14 mm ahead of the cornea's front by a surgeon's norm that the paper read does not itself measure. On this skull the brow's border stands 12.3 mm ahead of the cornea (z 100.0 against 87.7) and 4.5 mm behind the brow's crest. Its width was not found; the form's root is 15 mm across its foot.
- *Meets:* the brow's flat between the brows across the upper border, with no change of surface; the side walls round a soft turn.

**3. The bridge's back.** The ridge from the root to just above the tip.
- *Under it:* the nasal bones for its upper part, then the two upper side cartilages and the wall between the nostrils, which are one piece along the middle line. Bone ends and cartilage begins at one place on the back; the bones overlap the cartilages there by about 4 to 5 mm by an unconfirmed account.
- *Where:* on the form's back, `nzS(g, 0, 1, 1)` for `g` from 0 to 1: [0, 2.9, 93.7], [0, -13.5, 104.3], [0, -30.3, 114.7].
- *Size:* on the plain nose 43 mm from root to tip. Its line is straight, humped or scooped by `nose_line` and `nose_hump_at`; a hump stands at or about the bones' end.
- *What the bone says of it:* the old rule is that the soft back continues the bony one. The one method that tests it by mirroring the opening's edge matched on average and predicted nothing person by person; no direct test of hump, straight or scooped was found. So the back's line is read off the photograph and is not taken from the bone.
- *Meets:* the side walls along an edge that is sharp on a thin nose and round on a broad one (`nose_ridge`, `nose_root_w`, `nose_tip_w`); the tip across the break of line 6.

**4. The tip.** The rounded end of the nose's back.
- *Under it:* the two lower cartilages, each a thin plate bent in a U: its inner leg runs down the strip between the nostrils, its bend makes the tip, and its outer leg lies above and beside the nostril. The two bends stand side by side with a notch between.
- *Where:* its foremost place at [0, -36.6, 115.6], by `nose_at`, `nose_tip` and `nose_tip_w`.
- *Size:* from where the strip meets the lip forward to the tip is about 14 to 19 mm in the one series read, whose table and text disagree; the plain nose reads 19.7 mm from the wing's foot.
- *What the bone says of it,* from one test on 122 profile X-rays and one on 36: the line that continues the nose's spine meets the line that continues the last, down-turned stretch of the nasal bones on the tip's skin, within 0.3 mm on average and about 2 either way, which was the best of the rules tried; three times the spine's length, the oldest rule, came out 9 mm short and tied to nothing. The spine's line follows the nose's underside twice as closely as a level line does, though an earlier study found it hardly tied to the strip's direction, and the two disagree. A later set of straight-line rules from three lengths of the bone (root to spine, bones' end to under the spine, root to under the spine) gives the tip's reach and height; tested elsewhere it missed by 0.2 to 2.4 mm on one people and 1 to 5.5 on another. Worked on this skull's own lengths, those rules put the tip 45.5 mm below the face's origin, at y -32.5, where the form's tip is between y -32.5 and -36.6, and its length at 42.6 mm against the form's 43.4.
- *Meets:* the back across the break; each wing across a small flat (form 5); the strip below.

**5. The flat beside the tip.** A small triangle between the tip's bend and the nostril's rim where there is no cartilage and no fat, skin against skin. It is why a nostril's rim is thin at its front. Named; on this head it is the stretch between the form's end and each lobe, and it takes no measure.

**6. The strip between the nostrils.** From the tip's underside back to the lip.
- *Under it:* the inner legs of the two lower cartilages, ending in two feet on the wall between the nostrils, and that wall's lower edge.
- *Where:* on the form's end plane between the two nostrils, from under the tip back to the lower border.
- *Size:* about 7 mm wide by one unconfirmed figure, 9 to 11 by another series' own measure; on the plain nose the nostrils' inner edges leave about 7. Its length, and how far it hangs below the wing's rim in profile, were not found.
- *Its angle with the lip:* about 91 to 92 degrees in one people, 94 to 104 in several, 104 to 117 in others; it differs by people far more than by sex. It is `nose_turn` with the lip's own line.
- *Meets:* the lip at the lower border, where the lip's groove begins (`lip_groove`); each nostril at its inner rim.

**7. The wings.** The rounded flare each side of the tip that walls a nostril.
- *Under it:* no cartilage in the lobe itself by one cadaver account (unconfirmed, 15 of 15): skin, dense fat and muscle. The lower cartilage's outer leg lies above it and stops at the crease.
- *Where:* each a lobe beside the form, from `nzlB(s)` up to `nzlT(s)`, in its nostril's part.
- *Size:* across both wings 29 to 37 mm in three series and 45 to 47 in a fourth; the plain nose is 34.2. A wing's wall is about 7 to 8 mm thick in the one series read, a little thicker with age.
- *Against the eyes:* the old canon that the nose is as wide as the space between the inner corners holds on about 3 to 41% of people by series; on most the nose is wider. This skull's inner corners are 43 mm apart, the manner's wide-set eyes, so that canon is no check here, as the method notes found for every width ruled by the pupils.
- *Meets:* the form along the crease above it (line 2); the cheek along the crease behind it (line 1); the lip at its foot.

**8. The nostrils.** Two openings in the nose's underside.
- *Under it:* air. Each is walled by the strip inside, the wing outside and the flat beside the tip in front.
- *Where:* at `nzNc(s)`, long axis `nzNd(s)`, turned `nostril_turn` out from the nose's own.
- *Size:* about 12 mm long and 6.6 wide in men, 11 and 6 in women, in one people (unconfirmed); the plain nose's are 12.1 by 8.1.
- *Shape:* the standing scheme sorts nostrils into seven kinds by how far the long axis leans from pointing at the tip to lying across the face; the angle for each kind was not found. In one series of children 42% were teardrops, 39% triangles, 13% round and 6% four-sided. The two long axes meet at about 77 to 85 degrees in one people (unconfirmed), which is 38 to 43 a side against the plain nose's 25. Round nostrils lying across go with a tip that stands out little (unconfirmed).
- *Meets:* its rim all round, sharply; the sill behind.

**9. The sill and the wing's foot.** The low threshold behind each nostril, from the strip's foot out to where the wing joins the lip, and the wing's own joining.
- *Under it:* the upper jaw under the opening's rim, at 13.5 mm on the middle line and about 10 beside the wing.
- *Size:* between the two wings' joinings with the lip is less than across their widest; the difference is the wing's flare. No figure was found.
- *Meets:* the lip's body across the lower border; the cheek's fold begins at the wing's foot (line 7).

**10. A muzzle's end** (by `nose_dome`; 0.1 on a person, 1 on the five). On a creature the nose does not stand off the face: the face runs on to its end and the nose is that end, a dome as wide as the muzzle, with the nostrils on its front and sides. It is the form's own rule (`#muscle-features` 6): the end faces along the face, down on a person and forward on a muzzle. The cartilage runs on past the bone: about 5 cm past the nasal bones' tips on a horse; on a dog the middle wall's cartilage stands out past the upper jaw's front and is thick at its end; on a mouse the whole cartilage nose sits in the bony opening like a sliding joint and can be pushed out, drawn in and turned.

**11. The bare pad** (by `nose_pad`; 0 on a person and a horse). Hairless, wet, dark skin over a muzzle's end.
- *A dog's:* round both nostrils, usually black, cool and moist, thick skin raised in small areas with grooves between and no glands of its own; a middle furrow down it to the lip, which is a deep cleft on some breeds.
- *A cat's:* small, moist, its color by its coat's; a groove under it.
- *A cow's:* the pad and the middle of the upper lip are one bare plate (`lip_plate`), smooth, cool and wet from a layer of glands about 15 mm thick, marked into small many-sided areas; about 55 to 90 mm long and 35 to 50 wide on one breed; a middle groove on some animals and none on others.
- *A mouse's:* two small pads between the nostrils with a groove between, finely ridged.
- *A horse's:* none. The skin round its nostrils is haired, with long feeler hairs.

**12. A creature's nostril and its wing** (by `nostril`, `nostril_long`, `nostril_turn`, `nostril_hook`, `nostril_at`, `nose_wing`).
- *A horse's:* large, roughly oval, set aslant, the pair closer below than above, each between two wings that meet in a narrow upper corner and a wide round lower one. The inner wing is held by a comma-shaped cartilage hung loosely from the middle wall, so it swings; the outer wing has no cartilage. At the upper corner a blind pouch of thin dark skin runs back under the wing, the false nostril. It widens greatly at work, since a horse breathes by its nose alone; by how much was not found.
- *A cow's:* small for the muzzle, at the plate's sides, thick stiff wings, far less able to widen, no false nostril.
- *A dog's:* a comma, its broad part by the middle wall and its narrow tail running back and outward; the wings lift up and out as it breathes in hard.
- *A cat's:* walled by a fold of the wing with a groove below and outside it; said to be very mobile. Its shape was not found.
- *A mouse's:* not found.

## 4. Creases and lines

**1. The crease behind the wing** (by `wing_crease`).
- *Runs:* round the wing's back, from above it down behind it to its foot, where the wing meets the cheek.
- *Made by:* a bulge of fat beside the thinner lobe, and no muscle's hold, by one account (unconfirmed); deepest at the outer end of the lower cartilage's outer leg.
- *Depth and sharpness:* the sharpest line of the part at rest, a true tuck behind a full wing and a soft turn behind a flat one.
- *On everyone?* Not found in a source. It is given a measure whose low end is a soft turn.

**2. The crease above the wing** (by `wing_above`).
- *Runs:* forward from line 1's upper end, between the wing's lobe and the side wall above it, toward the tip.
- *Made by:* the lower edge of the lower cartilage's outer leg, where the lobe's fat begins.
- *On everyone?* No. It is often faint by one account (unconfirmed). On the form as built it is the line where each lobe meets the core, which `#muscle-features` (6) found to be what makes a front view read as a nose.

**3. The line across the root.** The brow's line 3, on the upper border, made by the one between the brows. It is the brow's sheet's and its measure's (`frown_lines`, at half); named here because it lies on the shared border. **M3**, and **C2**.

**4. The lines on the side wall.** Fine slanting wrinkles on the upper side wall in a scrunch or a broad smile, over a patch with no muscle under it between the one between the brows, the pincher, the wing's lifter and the eye's ring. They begin under a pull and stay with years. Not there at rest on the plain person. **M3**, and **C2**.

**5. The line across the lower nose** (by `nose_groove`). A level line across the back between the nose's upper two thirds and lower third, there at rest on about 6% of one series of 3,000, often in families; a groove on four in ten of those who have it, a faint line or a strip on most of the rest. It lies where the upper side cartilages and the lower cartilages join, so on this nose it is the skin dipping into that join of the frame, and the frame has to have the join for the line to have a place. Its depth and width were not found.

**6. The break above the tip.** Not a crease: the step in profile from the back's line to the tip's. It is the form's `nose_fair`, `nose_tip_w` and `nose_line` and takes no skin measure.

**7. The fold from the wing to the mouth's corner.** It begins at the wing's foot, on this part's outer border, and is the cheek's (`cheek_fold`, R4). The wing's lifter shapes its curve round the wing. This sheet fixes only its start: the outer border where it passes `nzDO(s)`.

**8. A notch in the tip** (by `tip_notch`, with `dome_gap`). A groove down the tip between the two lower cartilages' bends, which may run on into the strip. It shows where the bends stand apart, the pad between them is thin and the skin is thin; that account is surgeons' and no measured series or count was found. So it is no painted line: the two bends are modeled as two, `dome_gap` sets them apart, and `tip_notch` thins the pad and the skin between them. `nose_cleft` stays a muzzle's groove from the end to the lip.

## 5. Measures

The nose has its measures already, and nearly all of its shape is theirs. They are carried, not renamed, and the skin reads them; it writes none of them again.

**Carried, the bone's** (`reels/props/skull.toml`, the plain person's value in brackets): `nasal` (0.45), `nose_h` (0.035), `nose_open` (0.13), `nose_dark` (0; the `human` casting gives 0.012), `muzzle` (0.37), `muzzle_drop` (90), `snout_open` (0), `snout_notch`.

**Carried, the nose's own, twenty-six.** The first fourteen are `#muscle-nose-ears`'s; the rest were added in `#muscle-features` (6) and `#muscle-people`. The range is the span the castings use today, a little widened; the skull states none.

| Measure | What it changes | Range | Plain person |
|---|---|---|---|
| `nose_at` | how far from the bones' end toward the face's end the tip stands | 0 to 1 | 0.5 |
| `nose_slide` | the tip slid down the face, a share of `U` | -0.05 to 0.05 | 0 |
| `nose_tip` | how far the tip stands off the face's roof, a share of `U` | 0.02 to 0.2 | 0.15 |
| `nose_w` | the width across the two wings | 0.08 to 0.36 | 0.19 |
| `nose_root` | how far the back stands off the bones at the root | 0 to 0.04 | 0.012 |
| `nose_root_at` | how far down the bones the root begins | 0 to 1 | 0.4 |
| `nose_root_w` | the root's width | 0.05 to 0.14 | 0.085 |
| `nose_line` | the back's line, scooped (-1) through straight to humped (1) | -1 to 1 | 0 |
| `nose_hump_at` | where along the back the hump or scoop stands | 0.15 to 0.85 | 0.5 |
| `nose_ridge` | the back's width in the bridge against the straight run | 0.5 to 1 | 1 |
| `nose_fair` | how far the back is eased level where it reaches the tip | 0 to 2 | 0 |
| `nose_tip_w` | the back's width at the tip, thin to broad | 0.03 to 0.2 | 0.065 |
| `nose_point` | the tip from a ball (0) to a point (1) | 0 to 1 | 0 |
| `nose_turn` | the end tipped up (above 0) or hooked down, degrees | -20 to 30 | 6 |
| `nose_crook`, `nose_lean` | the bridge's and the tip's bend to one side | -0.03 to 0.03 | 0 |
| `nose_wing` | how far each wing stands out of the form | 0 to 0.04 | 0.018 |
| `nose_deep` | how far the form's foot reaches below the face's roof | 0.02 to 0.07 | 0.025 |
| `nostril` | a nostril's width | 0.015 to 0.07 | 0.045 |
| `nostril_long` | a nostril's length over its width | 1 to 2.5 | 1.5 |
| `nostril_turn` | its long way turned out from the nose's own, degrees | 0 to 60 | 25 |
| `nostril_hook` | a nostril from an oval (0) to a comma | 0 to 1 | 0 |
| `nostril_at` | on a dome, how far round from the back a nostril sits, degrees | 90 to 150 | 128 |
| `nose_dome` | the end from a flat plane under a tip (0) to a dome as wide as the nose (1) | 0 to 1 | 0.1 |
| `nose_cleft` | a groove down the end's middle to the lip | 0 to 0.01 | 0 |
| `nose_pad` | how far the end takes the bare pad's color | 0 to 1 | 0 |

From the head, a person's own, as the six castings give them: `own_nose_at`, `own_nose_tip`, `own_nose_tip_w`, `own_nose_turn`, `own_nose_w`, `own_nose_open`, `own_nose_fair`, `own_nose_root_at`, `own_nostril`. The mouth's `lip_groove`, `lip_split` and `lip_plate` are carried by the mouth's sheet and read here at the lower border.

**The measures already taken from photographs, carried under their names.** From `#muscle-people` in `notes/liven-method.md`; none is taken again. Each row is its photograph's reading, then the drawing's on the bare form.

| Row | Ruled as | Owner | Jobs | Lincoln | King | Monroe | Kahlo | Mona Lisa |
|---|---|---|---|---|---|---|---|---|
| F8, width | wing to wing over the mouth's width | `nose_w` | 0.58, 0.60 | 0.53, 0.53 | 0.80, 0.77 | 0.69, 0.68 | 0.67, 0.67 | 0.65, 0.64 |
| F9, the base's height | the nose's base as a share of the way from the eyes' line to the mouth's line | `nose_at` and the three below | 0.725, 0.71 | 0.74, 0.73 | 0.62, 0.64 | 0.65, 0.67 | 0.65, 0.65 | 0.74, 0.75 |
| P1, stand-off | the tip forward of the base, over eyes' line to base | `nose_tip` | 0.37, 0.34 | 0.56, 0.55 | 0.27, 0.27 | 0.25, 0.26 | blank | blank |
| The tip's rise | the tip above the base, over the same | `nose_turn`, `nose_tip_w` | 0.19, 0.23 | 0.29, 0.28 | 0.28, 0.28 | 0.28, 0.27 | blank | blank |
| P2, the back's line | its furthest stray from straight, over root to tip | `nose_line` | not read | 0 to -0.03, straight | not read | not read | blank | blank |
| P3, the underside | its rise toward the tip, degrees | `nose_turn` | not read | 6.5, about 5 | not read | not read | blank | blank |
| P4, the root | how far it lies behind the brow's front, over root to base | `nose_root`, `brow` | not read | 0.14, not read on the drawing | not read | not read | blank | blank |

What that work learned, which this part is held to: a nose in profile is four measures set together and read back (`nose_at`, `nose_turn`, `nose_tip_w`, `nose_tip`); `nose_at` places the tip and not the base, so a front view alone hoists the tip; a nose that stands off less hides its nostrils when its end is hooked; a smile widens the wings and is refused for width.

**What the carried measures mean from here.** A photograph shows skin, so every carried measure stays a measure of the outer nose, under its name, and the six people's rows stand. The frame is derived inward from them: each cartilage stands the skin's depth inside the outline the measures give. `nose_root` is the one whose reading changes: the root's depth is flesh, 6 mm at the border, and P4 rules it.

**The frame's own, three, all new:** `dome_gap`, the distance between the two bends (0.02 to 0.05 of `U`; plain 0.03, 5.5 mm); `nose_spine`, the spine's length forward (0.01 to 0.05; plain 0.03, 5.6 mm); `nose_spine_up`, its tilt, degrees (plain 5, read on the skull in B3a: at 5 the spine's line runs through the plain nose's tip). B3a also made the bone's corrections measures: `nasal` 0.36, `nasal_lean` 1, `nose_open_l` 0.67 and `nose_open` 0.136, with the outer nose counted from where it was measured by `nose_from` 0.45 and `nose_open_from` 0.13; the frame draws under `nose_frame`. Readings: `notes/skin/nose-frame-readings.md`.

**The skin's own.** Five, all new.

| Measure | What it changes | Range | Plain person | Moves |
|---|---|---|---|---|
| `wing_crease` | the crease behind the wing: 0 a soft turn from wing to cheek, 1 a deep tuck with the wing standing clear of the cheek | 0 to 1 | 0.5 | line 1; how the outer border meets the wing |
| `wing_above` | the crease above the wing: 0 the wing running into the side wall with no line, 1 a clear groove from the wing's back toward the tip | 0 to 1 | 0.3 | line 2 |
| `tip_notch` | the groove between the two bends: 0 the pad full and the skin bridging them as one ball, 1 the pad gone and the skin drawn in between two points | 0 to 1 | 0 | line 8 |
| `nose_groove` | the line across the lower nose: 0 the skin bridging the join of upper and lower cartilages, 1 dipping into it as a groove | 0 to 1 | 0 | line 5 |
| `nose_thick` | the skin's thickness over the cartilages, times the looked-up depths: thin skin shows the bends, the outer legs' edges and the bones' end; thick skin rounds them into one mass | 0.6 to 1.6 | 1 | forms 3 to 7 |

One switch beside them, no measure: `nose_skin`, 0 by default, which draws the part.

`nose_thick` does not move the outline: at a thicker skin the frame under it is smaller by as much, since the outline is what was measured.

Places in the range, as examples only:

- *A straight, narrow nose:* `nose_line` 0, `nose_w` 0.16, `nose_tip_w` 0.05, `wing_above` 0.5.
- *A humped one:* `nose_line` 0.6, `nose_hump_at` 0.4, `nose_turn` -10.
- *A snub or upturned one:* `nose_line` -0.4, `nose_turn` 20, `nose_tip` 0.11, the nostrils showing from the front.
- *A broad one:* `nose_w` 0.3, `nostril_turn` 50, `nose_tip_w` 0.13, `nose_tip` 0.09, `wing_crease` 0.7.
- *A fleshy tip:* `nose_tip_w` 0.13, `nose_point` 0, `wing_above` 0.1.
- *A crooked one:* `nose_crook` 0.01, `nose_lean` -0.01.
- *Long or short, high or low at the root:* the form's `nose_at`, `nose_root_at` and `nose_root`, and the bone's `nasal`.

The width over the height, times 100, is the old index: under 70 narrow, 70 to 85 medium, over 85 broad, with series' means from about 56 to 96. The plain nose reads 73. It is a place on two continuous measures and no kind. No measure here is a mark of a people, a sex, an age or an illness by itself: each is continuous and any person takes any amount of each.

## 6. Across the creatures

The castings are the templates of `reels/skull-castings.liven`. Looked-up facts are from section 11; the rest is what the casting already holds.

| Creature | What the part is | Measures and values | Forms a person does not have |
|---|---|---|---|
| Person | all of sections 3 and 4 | the plain values of section 5 | none |
| Horse | no pad: haired skin with long feeler hairs to the nostrils' rims; large slanted oval nostrils that widen greatly, each between a swinging inner wing and a soft outer one; a shallow groove down an unsplit lip. Long pointed nasal bones whose front third stands free over a notch, and cartilage 5 cm past them | `wing_crease` 0.2, `wing_above` 0; the casting's `nose_dome` 1, `nose_pad` 0, `nose_w` 0.22, `nostril` 0.06, `nose_at` 0.93, `nose_root_at` 0.8, `snout_open` 0.5, `snout_notch` 0.3 | the false nostril at the upper corner, named and not built until a casting asks; the skin stretched over the notch between the nasal bone and the upper jaw, a soft span as the temple is |
| Cow | one bare wet plate, the pad and the lip's middle together, marked in small many-sided areas; small stiff nostrils at its sides | `wing_crease` 0.3, `wing_above` 0; the casting's `nose_dome` 1, `lip_plate` 1, `nose_w` 0.28, `nostril` 0.05, `nose_at` 0.97. The casting gives no `nose_pad`: the plate is the lip's | the plate, shared with the mouth (R5); its marking is paint (C3) |
| Mouse | a small bare tip with two ridged pads and a groove between; a nose that slides and turns on its bone; the whisker pads beside and behind it, five rows a side | both 0; the casting's `nose_dome` 1, `nose_w` 0.1, `nostril` 0.018, `lip_split` 1, `snout_open` 0.6. The casting gives no `nose_pad`; B3 judges whether 0.5 reads | none built; the nostril's shape was not found |
| Dog | a black, wet pad round comma nostrils, a furrow down its middle to a lip that blends into it | `wing_crease` 0.4, `wing_above` 0; the casting's `nose_dome` 1, `nose_pad` 1, `nostril_hook` 0.6, `nostril_long` 1.8, `nose_cleft` 0.006, `lip_split` 0.6 | the pad and its furrow; a deep cleft on a short-faced dog |
| Cat | a small moist pad colored by the coat, a groove under it, a split lip, whisker pads each side | `wing_crease` 0.3, `wing_above` 0; the casting's `nose_dome` 1, `nose_pad` 1, `nostril_hook` 0.5, `nose_cleft` 0.005, `lip_split` 1 | the pad |

What carries across unchanged: the borders (the same lines on every skull, the outer one outside the opening's rim wherever the opening is); the cover's rule over the bony bridge; the form kept as the nose's outer shape; a wing that goes with its nostril. What a creature turns off is the nose standing off the face, by `nose_dome`: the root, the back and the side walls become one long cover over the muzzle's roof, most of the part by area, and the tip, the strip and the wings shrink into the muzzle's end. That is one rule with the measures at other values, and no second rule.

Depths on the creatures: none was found for any of the five. Each takes the person's depths scaled by its skull's unit, as the brow does, and B3's creature sheet is where that is judged. A pad's own thickness is the form's `nzpr` (0.007 `U`).

## 7. Reading a person from photographs

The rulers are the ones `#muscle-people` settled, since this skull's eyes are wide-set by the manner and the pupils are no ruler for the nose: widths over the mouth's width, heights over the way from the eyes' line to the mouth's line or to the nose's base. F is a level front, face at rest, mouth shut; P is a true profile, leveled by the ear's opening and the orbit's lower rim; Q is a three-quarter view; B is from below.

| Measure | View | Ruled between | Written as | Spoiled by |
|---|---|---|---|---|
| `nose_w` | F | the wings at their widest, and the mouth's two corners | F8: width over width | a smile or speech, which widen the wings by about a tenth; a lens too near, which swells the nose (refuse a picture whose ears are nearly hidden) |
| `nose_at` | F and P together | the eyes' line, the nose's base where its underside meets the lip, the mouth's line | F9: the base's share of the way down | a tipped chin; reading it from the front alone, which hoists the tip |
| `nose_tip` | P | the tip, the wing's back, the eyes' line and the base | P1: the tip forward of the base, over eyes' line to base | a head turned off true profile, which shortens it |
| `nose_turn`, `nose_tip_w` | P | the tip's height above the base; the underside's line against level | the rise over eyes' line to base; P3 in degrees | a tipped head: level it first |
| `nose_line`, `nose_hump_at` | P | the back's furthest stray from the straight line root to tip, and where along it | P2: stray over that line, a hump positive | glasses on the bridge |
| `nose_root`, `nose_root_at` | P | the root's deepest place, the brow's front, the eyes' line | P4: how far the root lies behind the brow's front, over root to base; its height against the eyes' line | brow hair; a frown |
| `nose_root_w`, `nose_ridge`, `nose_tip_w` | F under side light, Q | the back's lit width at the root, at its middle and at the tip | each over the width across the wings | flat front light, which hides the back's edges; make-up |
| `nostril`, `nostril_long`, `nostril_turn` | B; F where the tip is turned up | a nostril's length and width, and the angle of its long axis to the middle line | length over width; degrees; width over the width across the wings | a flare; a view not square from below |
| `nose_crook`, `nose_lean` | F | the back's middle and the tip's against the line from between the inner corners to the lip's groove | offset over the width across the wings | a turned head: check that the two outer eye corners are evenly off the middle |
| `wing_crease` | Q, and F under side light | the crease's shadow round the wing's back: how far round the wing it runs and how dark | its length over the wing's height, set against the range's ends | a smile, which deepens it and lifts the wing; flat light; retouching |
| `wing_above` | Q under side light | the groove from the wing's back toward the tip | its length over the wing's length, against the range's ends | a thick tip under flat light reads as none |
| `tip_notch`, `dome_gap` | F under side or top light; B | one highlight on the tip or two, and the gap between the two; from below, a groove down the tip | the gap over the width across the wings; the groove against the range's ends | flat light; a shine of oil or make-up |
| `nose_groove` | F and Q, face at rest | a level line across the back above the tip | there or not, and against the range's ends | a scrunch; glasses' mark |
| `nose_thick` | F under side light | how sharply the back's two edges, the bones' end and the tip's points show | a judgment against the range's ends, with the photograph beside the drawing | flat light; retouching |

What spoils every reading is as the eye's sheet says: a lens too near, a head turned more than about 5 degrees for a front row, any expression, retouching. A row no picture shows cleanly is left blank and said so, as Kahlo's and Mona Lisa's profile rows are.

**The rows B3 rules on Jobs.** Carried, and read again on the drawing with skin, since skin must not move a ruled row: F8 (photograph 0.58), F9 (0.725), P1 (0.37), the tip's rise (0.19). New in B3, from the pictures `#muscle-people` used (the two CC BY 2.0 fronts and the CC BY 4.0 profile, a 40 px nose good to 0.03 a share) or better ones found for the step: P2, P3 and P4, which were never read for him; how much nostril shows from the front, as the nostril's seen height over the width across the wings; `wing_crease` and `wing_above`, each a judgment against the range's ends, shown with the photograph's shadow beside the drawing's. Each ruled row within 5%, or within the picture's own error where that is wider and said. His casting keeps its approved flat values.

## 8. Motion

Built in M1 to M3. Written now so the build leaves the right things free. The first three pulls are built on the bare nose already (`#muscle-features` 3), and the skin must go with them.

| Muscle or pull | Moves | How | Must stay whole |
|---|---|---|---|
| The flarer, `dilator_naris` | each wing out, its nostril wider | the nostril's part slides out by 0.3 of the nostril's width at a full pull, 2.4 mm a side; the lobe and the wing's carried region go with it | the crease behind the wing stays one line and opens a little; no gap between wing and cheek |
| The pincher, `nasalis` | each wing in, the side wall pressed | the part slides in by 0.25 of the nostril's width; the side wall's skin above the wing gathers a little | the nostril does not shut to nothing; the back does not move |
| The lifter of wing and lip, `levator_alae` | the wing up the nose by 0.24 of the end's length and out a little; the upper lip with it | a sneer: the crease behind the wing deepens and rises, the fold to the mouth's corner deepens at its top, and the side wall's skin above is gathered into the lines of line 4 (M3) | the wing stays joined to the lip at its foot; the lines stay on the side wall and off the back |
| The one between the brows, `procerus` | the root's skin down | the line across the root (the brow's line 3, M3) | the bridge below the root, which is held |
| A smile, `zygomatic` | the wing, by 0.35 of its lifter's pull, as the skull already writes | measured on 50 people at a full smile: the wings' joinings with the lip part by about 4 mm, the widest across the wings grows about 3.8 mm, a tenth, and the nose reads about 2 mm longer as the tip dips; the tip came down in 58% of a second 50 | the strip stays on the lip; the nostrils stay two |
| The tip's depressor | the tip and the strip down | not in the skull; it may be absent on a person. Named, and built only if M1 finds the smile's dip wants it | the tip |
| A creature's nose | the whole end | a horse's nostrils widen far by four muscles; a dog's wings lift up and out; a mouse's whole nose tips, slides and turns. Each is the same three pulls at a creature's measures, plus the mouse's slide, named for M1 | the pad stays on the end |

Held and free. The skull's `skin_points` already say: the nose's bridge is held to bone; the nostril's wings are free. This part adds: held along the bony bridge and both bony side walls, hardest at the bones' end where the skin is thinnest; loosely at the root, where it goes with the one between the brows; the tip and the strip go with their cartilage; the wings and the sills are free, and go with the nostril's part.

Written in the pose where the skin is most gathered, as section 9's first rule asks: at rest, the wings neither flared nor lifted. A flare only stretches the skin behind the wing. A sneer gathers the side wall's skin above the wing, which a still sheet cannot do by stretching; that is M3's, and the build leaves the stretch of side wall above each wing free to be carried by the nostril's part.

## 9. Means

**What B1 and B2 taught, taken as given.** A part passes when it is a few plain pieces: what the skull already has, made skin; skin that does not move as one still sheet written as rings in space, worked once at rest; `soften` for tone patches; no edge asked to meet another exactly, the two lap; a band of shade cured by the surface's shape, a steep fall and then a turn at once, never by more smoothing; rings stepped evenly where a sheet goes from one depth to another, since a mesh of rings in space is a uniform cubic through its rings; and what moves is a part that turns or slides, never a surface worked again in each frame.


**The order, on the user's word: bone, then cartilage, then skin.** A skin laid over a form that is neither cartilage nor skin has nothing true under it, so the nose is built from the inside out, in two steps of the run sheet.

- *B3a, the frame.* The bone is corrected: the nasal bones' length, the opening's length and the bones' lean, so the bones run forward along the bridge and end about 3 mm under the nose's back; the nose's spine is added. Then the cartilages of form 0 are modeled as they are: the middle wall's edge, the two upper side cartilages, the two lower cartilages each with its inner leg, bend, middle leg and outer leg, the grains at the outer leg's end, and the pad between the bends. Each is a thin plate at its looked-up size, in the part it moves with: the lower cartilage's outer leg goes with its nostril's part. It is judged on bare bone as an anatomy plate, against form 0's numbers.
- *B3, the skin.* One surface over the whole nose, from the brow's border to the lip.

**How the frame is sized.** From the outside in. The carried measures give the outer nose; the looked-up depths of form 1, times `nose_thick`, give how far inside it each cartilage stands. So the frame under a broad nose is broad, and the measured outline is met by construction and then checked.

**As B3a built it (2026-12-14; `notes/skin/nose-frame-readings.md`).** Four things the build settled that this sheet did not say:

- *A place on the outer nose.* Every cartilage laid against the skin is written by the outer nose's own address: how far along its line (`nft`), the angle round it (`nfa`) and the depth under its surface (`nfd`), with `nfW(t, ang, s, d)` the point at a depth. The outer leg is laid on that surface's curve (`loP`), so it is convex as the wall is.
- *The outer leg stands outside the existing side wall at its rear.* The existing outer nose's side wall, 7 to 9.4 mm from the middle line at the leg's end, can hold a leg of form 0's length at 26 to 28 degrees at most, and form 0 says 32 to 40. The frame is true to form 0, set out by `loE` (4.8 mm), so the rear two fifths of each leg and its grains stand outside today's wall, the end by 1.8 mm. B3's skin is that much wider over the wings' upper part: settled by the user on 2026-12-14, the frame true to form 0 as the more naturalistic and flexible result, and the existing wall there no target for the skin.
- *The outer leg's height above the rim* is read as a height along the nose's own line (`nft` of the rim less `nft` of the leg's lower edge), not a straight distance, since the looked-up figure is taken that way on a nose seen from the side.
- *For reading the plate only:* the bends stand 5.4 mm in from the tip's surface so the tip's skin is 2.5 mm or more; the upper cartilage's lower edge laps 2 to 2.7 mm under the outer leg's upper edge over the plate's middle and back; each leg's end closes round; the seams of the two nasal bones are drawn lines (`nasal-seam-m`, `-r`, `-l`); each piece has a tint.

**What becomes of the existing nose.**

- *Kept:* every one of its measures, under its name, as a measure of the outer nose; its formulas for the outline (`nzS`, `nzP` and the rest) as the target the skin is checked against; the two nostril parts and the three pulls; on a muzzle, the pad and the cleft.
- *Replaced:* the form `nose` itself, the two lobes and the dark ovoid nostrils as drawn surfaces. They draw while `nose_skin` is 0, so every casting and look stays as it is, and are retired when the people and the creatures are cast again on the new nose.
- *Thinned or left out while the skin draws:* the nose's muscles as drawn, as B2 did with the frowner.

**How skin lies on the nose (2026-12-14, the quest `nose-rules`).** This replaces the account of one cast sheet, which failed in four rounds (`notes/skin/nose-readings.md`, at its head). There is no whole-nose surface, no single mat of skin and no single `cast`. The nose's skin is made of parts, each part follows one of five rules, and each rule was drawn flat over the frame's sections before anything is modeled. The study the rules rest on is `notes/skin/nose-study-human.md` and `notes/skin/nose-study-creatures.md`, each fact with its source, its license and whether it was confirmed; the flat proof is the notebook `notebooks/nose/`.

**The rules.** Six kinds were proposed. The proof kept five, because span and tether turned out to be one measure.

1. *Cover.* Skin lies on bone or cartilage at the depth looked up for the place (form 1's table), measured through space and not along one section, and it bends no tighter than its own thickness (2 mm on the plain person, times `nose_thick`). This is the thin, loose skin of the upper two thirds and the thick, stuck skin over the tip alike: only the depth and the stiffness differ.
2. *Reach.* At each place the skin bridges a hollow no wider than its reach there and dips into a wider one. A wide reach is skin under tension with fat beneath, a narrow one is skin held down. The reach is 14 mm on the side wall at the root and the bones' end, where the skin runs taut from the back to the cheek; 7 mm above the tip; and from 5 mm down to the skin's own bend in the crease behind the wing, by `wing_crease`. Span and tether are the two ends of this one number.
3. *Body.* The wing is a form of the skin's own: a wall round the nostril's air, with no cartilage in it. The wall is not one thickness. It is full at the nostril's back and outer side and thin (2.6 mm) at its front and toward the middle, where two skins meet with nothing between. Its full thickness is not looked up but solved, from the outside in: half the width across the wings less the air's outer reach, 5.3 mm on the plain person, which falls between the two looked-up series (3.5 to 4 by caliper, 7 to 8).
4. *Fold.* The wall ends at the nostril's opening in a round of half its thickness and the skin runs on inside as lining. The opening is a little narrower than the room just inside it (the rim curls in, 0.85 of the room's width).
5. *Join.* The lip under the nose and the cheek beside it take their own looked-up depths over the bone (13.5 under the nose, 11.5 on the lip, 8 on the cheek beside the wing). The join is the same cover and reach, on the neighbor's ground.

**Each part, by rule.**

| Part | Rule | By what measures |
|---|---|---|
| Root and the bony back | cover on bone, 6 thinning to 3 at the bones' end | the depths of form 1; the bone's `nasal`, `nasal_lean` |
| Side walls | cover on bone and upper cartilage, 3; reach 14 out to the cheek | the depths; the reach |
| Back over the cartilage, above the tip | cover, 2.2 rising to 4.8; reach 7 | `nose_thick`; `nose_groove` as the reach across the join of upper and lower cartilages |
| Tip | cover on the two bends and the pad between them, 3.6 | `nose_thick`; `tip_notch` as the reach between the bends |
| Strip between the nostrils | cover on the middle legs, 2.8 | `nose_thick` |
| Wings | body round the air; fold at the opening | `nose_w` (the wall is solved from it); `wing_crease` as the reach behind the wing; `wing_above` as the reach above it |
| Nostrils and sills | fold | `nostril`, `nostril_turn`, `nostril_long`, `nostril_hook` as the air's opening |
| Run into lip and cheek | join | the neighbor's depths |

**Across people.** A narrow thin-skinned nose, a broad fleshy one, a humped one and a snub one were laid by the same rules at other settings (folios 2 to 5): `nose_thick` 0.7 and 1.4, the width 28.8 and 45 mm, the nostril turned 50 degrees on the broad one, the frame's own `nose_line` and `nose_turn` for the hump and the snub. The hump and the scoop are the frame's and need no rule of the skin's.

**What the measures of section 5 become.** The carried measures stay measures of the outer nose. Of the skin's five: `nose_thick` is kept as written. `wing_crease`, `wing_above`, `tip_notch` and `nose_groove` are kept under their names and given one meaning, the reach at their place, in place of four separate means. *Added:* the wing's wall where it is thinnest (2.6 mm, times `nose_thick`); the nostril's air as a width of its own, 6.6 mm on the plain person where the built ovoid is 8.1; the rim's curl, 0.85. *Replaced:* the wall's thickness as a looked-up number, by the wall solved from `nose_w`.

**What the proof found against the tree as it stands.**

- By the looked-up depths the lip under the nose stands about 5 mm in front of the lip as built, and the cheek beside the wing 5 to 8 mm in front of the built outer form's base, which sits behind the tip of the nose's spine. The wing's back is otherwise buried in the cheek. On paper the opening was moved 5 mm forward and the cheek's depth taken as 8 where 10 was looked up. The joins are built last, and this is theirs to settle.
- The wings come to 33.5 mm across on the plain person against 34.2 measured, and 27.8 against 28.8 on the narrow one: within 0.5 mm a side, at its edge on the narrow nose.
- Across the bones' end the laid line is a narrow thumb with hollow flanks, steeper than the gentle slope a real side wall shows there. The reach of 14 is the weakest number of the five rules.
- The nostril's opening is laid as a blunt oval. A real one, seen from below, is a teardrop with a pointed front end.

**The creatures: not proved.** The same proof was run on the five castings (folios 6 to 10) and failed on every one, for one cause that is not the skin's. A casting's bone ends its roof far behind the tip (45 mm on the dog), and from there forward the nose as built stands 12 to 25 mm over the only bone under it, the palate: the built form is the muzzle's whole roof, not a nose on a muzzle. No frame of cartilage is built for a creature either. So cover has nothing to lie on and the laid line is the built form's own outline. Before skin can be laid on a creature by rule it needs what the person got in B3a: its nasal bones run to near the tip, the cartilage past them, and its pad as a body, with the comma nostril and the wall that stiffens it (the upper outer wall on a dog, the outer on a cow, the inner on a horse; `nose-study-creatures.md`). No depth, pad size or nostril size was found for any of the five.

**Owed to the study.** The range across people (narrow and broad, thin and fleshy, the tip's and the wings' kinds, the nostril's shapes and axes, how much of the strip shows, what age does) was not looked up to the end: its lookup was stopped. What stands in for it is section 5's examples and the photographs in the quest's scratch folder, looked at and not measured.

**The build, on the user's word, one part at a time** behind `nose_skin`, each a written surface whose shape the rule gives, with the frame under it as the check on its depths: the back and the side walls, then the tip, then the strip, then the wings with their nostrils and sills, and the joins last. The borders stay as settled: the upper edge runs 3 mm past the brow's border and under the brow's skin, and along the eye's inner border the skin laps the eye's still skin. The lines of motion at the root and on the side wall are toned art, nothing drawn at 0.

## 10. The build's sheets and bar

B3 is run as a quest (`docs/quests.md`, `/quest B3`), never on an arc: one goal stated as a picture, one judge sheet of the real skull drawn the same way every round, rounds of one idea each, a surface's faults read by `liven measure` before a sheet is drawn. It runs `Scripts/check-skin.sh` (`just skin`) before its first round and after its last, and at its close adds the nose's surface to that script: a measure file `reels/measure/nose-skin.measure.toml` with its settings and bounds, and pins for any casting its new defaults would move. Beyond the build step's shape in `notes/skin-run.md`:

- **B3a first, a quest of its own.** Its judge sheet is the frame on bare bone from the front, at three-quarters, in profile and from below, beside form 0's numbers; its bar is each size of form 0 within its looked-up range by formula, the bones' end 3 mm under the measured back, and a plate that a person who knows the nose's cartilages names piece by piece. It pins the castings its new bone defaults would move.
- **B3's first hour.** Before any round: the four questions of section 9, each on the real skull with B3a's frame. Then the bare sheet alone at the looked-up depths, with every skin measure as plain, from the four views, to learn what it costs to load and whether it reads as a nose or a bag. An engine gap found there is isolated on a small member before any brief.
- **Views.** Front first and largest: the middle of the face on the skull, with B1's eyes and B2's brow drawn and the bone and muscle below and beside the nose showing, so that it is seen to be a part and no whole head. Then three-quarter from both sides, which judges the side wall, the inner corner's hollow and the wing's crease. Then true profile, which judges the root, the back's line and the tip. Then from below, at 35 degrees and steeply at about 60, for the nostrils, the strip, the sills and the wings' feet. Each drawn alone at the size it is judged at, with no `--scale`.
- **The variants sheet.** The five skin measures and `dome_gap` low and high alone. Then the carried measures that the frame and the skin must follow, one each way: `nose_w`, `nose_tip`, `nose_turn`, `nose_line`, `nose_root`, `nose_root_w`, `nose_tip_w`, `nostril_turn`. Then the bone's that move the borders: `nose_open`, `nasal`, `orbit_set_in`, `brow`. Then two pairs that must not be confused: a broad nose from `nose_w` against one from `nose_tip_w`, and a deep root from `nose_root` against one from the bone's `brow`.
- **The test from the front.** With the eyes and the brow round it and nothing else of the face, a person shown the sheet says "a nose" and can say which of two neighbors is the broad one and which the upturned one, with no caption. A nose that reads as a beak set on a mask, a tent between the eyes, a form with a seam down its side or across its back, or a muzzle fails, whatever its numbers.
- **Numbers.**
  - No bone, muscle or inside color through the skin from the judge's views, by `liven measure`'s shows-through and by pixel over the whole picture, never inside a box; none at [17.8, 0.4, 87.7] mm and its mirror (about [19.8, 0.5, 97.3] px).
  - No crossing and no fold past 120 degrees on the skin; with `nose_skin` at 0 the existing form reads as it does today (0 folds, its sharpest edge 102 degrees).
  - Each depth of form 1's table within 1 mm, by the formula and on the middle line by the profile's outline: 6 at the border, 13.5 under the nose, 10 beside the wing.
  - The measured outline met: on the plain person the skin's width across the wings (34.2 mm), its tip and its base lie within 0.5 mm of the carried formulas' outline, and the six people's ruled rows read on the skin within their old error.
  - The skin's depth over each piece of the frame within 0.5 mm of form 1's table times `nose_thick`: about 2 at the bones' end, 4.8 just above the tip, 3 to 4 at the tip, 3 on the strip.
  - The root 9 to 14 mm ahead of the cornea and behind the brow's crest.
  - The lap with the brow's skin and with each eye's shows no gap, no bone and no inside color, by pixel against the same view with the gap plugged.
  - Jobs's rows within 5%.
  - `./check-looks` unchanged with every new param at its default, and `Scripts/check-skin.sh` green before and after, with the brow's and the eye's bounds as they stand.
- **The creatures.** Each of the five with its own values from section 6, beside the same head with the person's values. The dog is the test of the pad on a skin-covered muzzle; the horse of haired skin to the nostril's rim and of the span over its notch; the cow of the plate shared with the lip; the mouse and the cat of a part that is nearly all roof.
- **Cost.** The skull with this part drawn loads within twice the skull with the eyes and the brow drawn, and a skull that draws none of them loads as it did. A frame in which only the wings move paints within three times a frame at rest.

## 11. Sources

Facts only were taken, each put in our own words and round numbers. No text, table or figure of any source is in the tree. Searches named anatomy and species alone and nothing of the project or its people. EyeWiki was not opened. The pages were read through three lookups run for this step, mostly through a fetch that summarizes a page and, for the open papers, through Europe PMC's full text, since PubMed's own pages refused; "read" below means read that way. Each license is as the page states it.

**The bone and the depths.**

| Source | License | Taken from it |
|---|---|---|
| "Global facial soft tissue thicknesses for craniofacial identification (2023)", Int J Legal Med 2024. First part read, its pooled table among it | CC BY 4.0 | every depth of form 1's table |
| Sarilita and others, nose profile estimation in Scottish subadults and Indonesian adults, Int J Legal Med 2018. Read | CC BY 4.0 | the straight-line rules from three lengths of bone, restated there, and how far they missed on two peoples |
| Ryu and others, the nose against its opening by CT in Korean adults, Sci Rep 2020. Read | CC BY 4.0 | the opening's width; the width across the wings over it, and how weak the tie is |
| Eskandarlou and Motamed, four nasal deformities in rhinoplasty, World J Plast Surg 2014. Read | CC BY 3.0 | the root's place ahead of the cornea, as a norm it cites |
| Jomah and others, nasal skin thickness by CT, PRS Global Open 2019. Read | CC BY-NC-ND 4.0; facts only | the skin's own thickness at four places |
| Alharethy and others, the nose by CT, Ann Saudi Med 2017. Read | CC BY-NC-ND 4.0; facts only | the nasal bones' length; the angle at the root |
| Fonseca and others, the nasal bones (a letter), Aesthet Surg J 2022. Read | CC BY-NC-ND 4.0; facts only | where bone ends and cartilage begins on the back |
| Rynn and Wilkinson, the hard and soft nose in profile, Am J Phys Anthropol 2006, from a university's copy. Read | none stated on the copy; taken as all rights reserved; facts only | which of the old rules for the tip held and by how much; the spine's line against the underside |
| Moreddu and others, the opening in adults, Surg Radiol Anat 2013. Abstract only | not open; facts only | the opening's width and height by sex |

**The nose's surface.**

| Source | License | Taken from it |
|---|---|---|
| Jimoh and others, the nose's measures in Nigerian adults, Braz J Otorhinolaryngol 2011. Read | CC BY 4.0 | height, width, the tip's reach, the index's bounds and means, the wing's thickness |
| Al-Sebaei, three old canons of the face tested, Head Face Med 2015. Read | CC BY 4.0 | the width across the wings; how seldom it equals the space between the eyes |
| Ballin and others, the nose in one Brazilian city, Braz J Otorhinolaryngol 2018. Read | CC BY 4.0 | the angles at the root and under the nose |
| Jankowska and others, methods of reading the nose's profile (a review), Biomed Res Int 2021. First two thirds read | CC BY | the angle under the nose by people |
| Abdulrasheed and Eneye, nostril shapes in children, Plast Surg Int 2013. Read | CC BY | the shares of four nostril shapes |
| Yi and Kim, 2026, J Cosmet Dermatol; Yi and others, 2022, Toxins. Read | CC BY 4.0 | the lines on the side wall and at the root, and which muscle makes each |
| Beiraghi-Toosi and others, two papers on the nose in a smile, World J Plast Surg 2016. Read | CC BY 3.0 | how far the wings part and the nose lengthens in a smile |
| Omer and others, Front Surg 2024. Read | CC BY | the flat beside the tip |
| Shastri and others, the nose by age, Natl J Maxillofac Surg 2021. Read | CC BY-NC-SA 4.0; facts only, no wording | height and width in one people; change with age, for C2 |
| Kim and others, noses twelve years apart, Clin Exp Otorhinolaryngol 2024; Uzun and Ozdemir, Braz J Otorhinolaryngol 2014. Read | CC BY-NC 4.0; CC BY-NC-ND 3.0; facts only | change with age, for C2; the index's spread in one people |
| Farkas and Cheung, nostril asymmetry, Cleft Palate J 1979. First four pages of a scan | none stated; one fact | that nostrils are sorted in seven kinds by the long axis's lean |
| NIH, Elements of Morphology, "Anatomy of the Nose" | none stated; a US government page; facts only | the strip between the nostrils |
| Wikipedia: Human nose, Transverse nasal crease, Nasolabial fold | CC BY-SA 4.0; facts only, no wording | the cartilages and what each makes; the line across the lower nose; the fold's course |

**The creatures.**

| Source | License | Taken from it |
|---|---|---|
| Sisson, *A Text-book of Veterinary Anatomy*, 1910, on Project Gutenberg. Read; a copy of its text is in the ignored `scratch/nose-research/` and not in the tree | its page says it is not protected by US copyright | nearly every fact of the horse's, the cow's and the dog's nose: skin, nostril, wings, cartilages, bones |
| Díaz Martínez and others, the nasal cavity of big cats and the cat, Animals 2024. Read | CC BY | the cat's cartilages and its bony opening |
| Haidarliu and others, the mouse's nose and whisker muscles, Anat Rec 2014, and the rat's, 2013, from a university's copies. Read | © Wiley; facts only | the mouse's pads, its sliding nose, its muscles and whisker rows |
| Hutt and others, the dog's pad, Vet Dermatol 2015. Introduction only | © its societies; facts only | the pad's skin |
| Maala and Lalusis, the muzzle of one breed of cattle, Philipp J Vet Med 2000. Abstract only | none stated; facts only | the plate's size; a middle groove on some |
| Xi and others, sniffing in animals, Front Vet Sci 2023; Liu and others, J Vet Intern Med 2016. Read in part | not stated in the text read; CC BY-NC 4.0; facts only | a dog's wings lifting; a cat's mobile nostrils |
| Wikipedia: Rhinarium, Whiskers, Respiratory system of the horse, Cat anatomy | CC BY-SA 4.0; facts only, no wording | the cat's pad; whisker rows; that a horse breathes by its nose |
| The project's own castings in `reels/skull-castings.liven` and the method notes | ours | each creature's bone and nose |

**The frame: cartilages, bone and skin's thickness,** from a fourth lookup. "Abstract" means only the abstract was read; each such record states no license and is taken as the publisher's, facts only.

| Source | License | Taken from it |
|---|---|---|
| El-Shaarawy, the nose's cartilages in Egyptian cadavers, Folia Morphol 2016. Read | © Via Medica, no open license; facts only | every cartilage's length, width, thickness and shape; the parting of the middle legs; the pad between the bends |
| Khoa and others, the lower cartilages in Vietnamese cadavers, Open Access Maced J Med Sci 2019. Read | CC BY-NC 4.0; facts only | the legs' lengths; the bends' distance; the feet's flare; the outer leg against the rim |
| "Structural characteristics of the Iranians nose", Iran J Otorhinolaryngol 2020. Read | CC BY 3.0 | the outer leg's width and thickness; its lower edge's distance from the rim |
| Loghmani and others, the outer leg's angle, World J Plast Surg 2021. Read | CC BY 3.0 | the outer leg's angle with the middle line |
| Kim, Chung and Lee, the overlap under the bones in Koreans, Clin Exp Otorhinolaryngol 2008. Read | CC BY-NC 3.0; facts only | the upper cartilage's run under the bones |
| "Anatomical variations in keystone area in Nepalese noses", JNMA 2024. Read | CC BY 4.0 | the same, and the cartilage back's length |
| "Surgical anatomy for Asian rhinoplasty", parts I to III, Arch Craniofac Surg 2019 to 2023. Read | CC BY-NC 4.0; facts only | the upper cartilage's join with the middle wall; the outer leg's end and its grains; fat under the skin above the tip |
| Zamani Naser and Panahi Boroujeni, the bony nose by CBCT, Int Sch Res Notices 2014. Read | CC BY 3.0 | the nasal bones' length; the opening's width |
| "From structure to aesthetics: the importance of nasal bone thickness", J Clin Med 2026. Read | CC BY | the nasal bones' thickness |
| "Ultrasonographic evaluation of nasal tip anatomy", Arch Plast Surg 2026. Read | CC BY 4.0 | the middle wall's thickness; skin's thickness at root, bones' end and tip |
| A CT study of the nose in healthy adults and others, Medicine (Baltimore) 2024. Read | CC BY-NC 4.0; facts only | the nasal bones' length; the angle at the root |
| Abstracts: Hwang 2005 (bones and opening in Korean skulls); Lazovic 2015 (the bones' profile); Ozbey and Sadik 2026 and Goh 2019 (the spine); Mowlavi 2006, Hwang 2010, Han 2018 (the middle wall); de Pochat 2012, Yoo 2014 (the upper cartilages); Dhong 2002, Patel 2004, Ebrahimi 2012, Greenlund 2023 (the lower cartilages and the grains); Dey 2019, Chen 2024, Ozkul 2013 (skin's thickness, above the tip and on the wing among it); Ali-Salaam 2002, Dowlatshahi 2020 (the wing's lobe); Shelley 1997, Waller and Haber 2012, Pavithran 1989, Sathyanarayana 2012 (the line across the lower nose) | none stated; facts only | as named |

Not found in this lookup, twice sought: the bends' own angle; the gap at which a notch shows and how many people have one; how far the upper cartilage's edge lies under the outer leg; the nasal bones' width at top, waist and end; the bones' angle to a level line; the spine's direction; the lower line's depth; the side wall's skin.

**Through search summaries only, and so unconfirmed.** Each is marked where it is used: the bones' overlap on the cartilages; the lobe with no cartilage; what makes the crease behind the wing and how faint the one above it can be; nostril length and width and the angle between the two long axes in one people; the strip's width; round nostrils with a low tip; the horse's pouch's depth; a cat's whisker count.

**Looked for twice and not found.** None is guessed at in the sheet. By the user's word on the eye's sheet, what no source gives is measured on photographs and on the skull.

- Skin's depth on the side wall, at the eye's inner corner, on the wing and just above the tip.
- The nasal bones' width; the root's width; how far the root lies behind the brow in mm.
- The older rules for width from the opening (add a fixed 10 mm, and the later straight-line rules) and their tests; a direct test of the bones' line against the back's.
- The angle of each of the seven nostril kinds; how much nostril shows from the front for a given turn of the tip; how far the strip hangs below the wing's rim; the strip's length.
- Whether everyone has a crease behind the wing; exactly where the cheek's fold starts against the wing; a notched tip.
- For the creatures: any nostril's or pad's size but the cow's plate; how far a horse's nostril widens; a mouse's nostril and whether its lip is split; a cat's nostril shape and its pad's surface; any skin-to-bone depth.

## 12. Open questions

1. **The existing nose is kept as the nose's outer surface,** made skin, with its root raised to the brow's border, and one still sheet added only for the side walls, the root's flanks and the base. The other way is a sheet over the whole nose, which this sheet argues against. Is keeping the form right?
2. **The bone under the nose is wrong in two ways:** the nasal bones are 30 mm long against a real 21 to 23, and their ridge stands 12 mm under the nose's back at their end against a real 3. It is hidden under skin. Should B3 reopen the bone, as B2 did the brow, or only if a sheet with the skin faded shows it?
3. **Two new measures only,** `wing_crease` and `wing_above`; nothing for a notched tip, the line across the lower nose or a horse's false nostril until a casting asks. Is that the right size?
4. **The eye's inner border lies in the bone.** B3 would stand the eye's still skin's outer edge out along that stretch to the nose's depth less a lap, behind `nose_skin`, as B2 did under the brow, with the default leaving the eye as approved. Is B3 free to do that, or is it J1's?

**The user's answers, 2026-12-14.**

- *Question 1:* one skin over the whole nose, and not the existing form made skin. The form was shaped against photographs and is neither cartilage nor skin; the cartilage is modeled first and only then the skin. Sections 3 (form 0), 5, 9 and 10 were rewritten to this on the same day.
- *Question 2:* reopen the bone, so the numbers come out true. B3a sets the nasal bones' length (a real 21 to 26 mm), the opening's length (28 to 36) and the bones' lean, so that the nose's back stands about 3 mm off the bone at their end. The creatures' and the people's castings are pinned to the values they were made on, as B2 pinned them.
- *Question 3:* no false nostril on the horse. The notched tip and the line across the lower nose are built in now, so the architecture is there: `tip_notch` with `dome_gap`, and `nose_groove`, each at 0 on the plain person, and `nose_thick` with them. Five skin measures and three of the frame.
- *Question 4:* B3 is free to stand the eye's inner edge out to the nose's depth, as B2 did under the brow.

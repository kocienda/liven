# head-in-depth

## The question

Can the individual's head, built in depth from the flat rig's measures, draw a particular person from every
heading, under any light, and still be the approved face from the front?

What would answer it: Jobs's head, cast by the flat rig's own `[template.jobs]`, lying on the flat head at
heading 0, reading as the same man at eight headings, and holding up under more than one way of lighting it.

This is step `#head` of `notes/liven-method.md`. The rule above all others: the approved flat work is carried
forward, never redrawn.

## References

None. No photograph and no other artist's picture was used; the only source is the flat rig,
`spikes/target-frames/props/individual.toml`, and its casting in `spikes/target-frames/individual.liven`.

## Round 1: Jobs, carried over, and a ladder of light

### Step 0, the ring check

A ring's `at`, `size`, `radii` and `shift` all take a cast member's params and `=` formulas. Nothing was refused.
Accepted, each tried in a scratch member and seen to follow `--with`:

- `"$param"` as `at`, and as an element of `size` and of `shift`;
- `"= formula"` as `at`;
- `"= formula"` as the whole of `size`, `shift` and `radii`, the formula a `fn` that gives a list;
- a list whose elements are each a `"= …"` string.

So the skull's rings are formulas of the flat landmarks and no number is written by hand. There is no fake 1.

### What was built

- `props/head.toml`: the flat rig's `bingo` block and params, whole, then the head in depth. The skull is one
  loft of 24 rings, each standing at a point of the flat outline's four cubics and as wide as the outline is
  there; its depth is seven new params (`skull_d`, `brow_slope`, `ridge_out`, `midface`, `chin_out`, `cheek_out`,
  `jaw_angle`). Sockets, brow ridge, cheekbones, muzzle and chin are relief in the rings. The eyes, brows, mouth,
  age lines, beard, hair and its light are the flat rig's own shapes laid on the surface as art; the nose and the
  ears are forms; the glasses are slabs with lofted arms. Its header lists what is carried and what is not.
- `props/individual.toml`, `props/hand.toml`: copied unchanged.
- `styles/head.toml`: Neomod's style, with four roles added for Jobs's skin.
- `headings.liven`: the flat head, the head at 0 to 315 degrees by 45, and the flat head at half opacity over
  heading 0. Orthographic, so the two are one size.
- `turning.liven`: once round in six seconds, through the perspective camera a movie with none is given.
- `light.liven`: the ladder, rows A to F, front and at 40 degrees.

`[template.jobs]` is copied into each movie unchanged, and `cast-member = "head"` on a use that says
`like = "jobs"` casts the new head with it: the same `with`, no key added or renamed.

### What the sheets show

`out/r1/index.png`, and at full size `out/r1/headings-full.png` and `out/r1/light-full.png`; the movie is
`out/r1/turning.mp4`.

**Heading 0 against the flat head.** The outline lies on the flat skull's: the overlay shows no second edge at
the jaw, the cheeks or the crown. The eyes, lids, brows, glasses, mouth, age lines and hairline land where the
flat ones are and are the flat shapes. It reads as the same man. It is not yet the approved face:

- The nose is nearly gone. The flat nose is one mark in a deeper skin; here it is a form in the skin's color, and
  from the front a form shows only by its shade. Under this light that is a sliver.
- The hair does not stand off the skull. The flat hair rises about 1.5 above the crown and is the head's outline;
  here it is color on the skull, so the head is a little smaller at the top and sides.
- The beard is one tone under the light and reads heavier and more like a mask than the flat stubble.
- Curves drawn as art are faceted (the mouth is four straight pieces; the brows have corners). See below.
- The side away from the light carries a hard shade the flat face does not have.
- The ears stand lower and squarer than the flat rounds.

**The weakest heading is the profile, 90 and 270.** The flat rig says nothing about the side, so it is the part
drawn new, and it shows: the jaw's underside is still long and steep from the chin to the ear, the face's front is
close to one plane with no lips, the ear is a lump with no drawing in it, and the beard, which the flat rig
defines by where it lies seen from the front, spreads over the whole side of the face up to eye level. Two
corrections came during the round, on the user's eye: the jaw ran on past its corner and the neck was as deep as
it is wide (it now has a corner under the ear and a neck 1.75 times deeper than wide), and the skull had no back
(its widest point was above the eyes and it tucked in by mid-ear; it now stays full to the ear lobe). Both are
better and neither is finished. The neck is still the flat rig's 12.5 wide seen from the front and the back,
which is thin beside a real one.

135 to 225 are the back of a head and hold up. 45 and 315 are the best of the turned views.

**The ladder.**

- A, one tone and a crescent: clean, and closest to the flat face. The head barely turns under it.
- B, two tones: the form reads. The edge is ragged where it crosses the relief of the socket and the cheek.
- C, three tones in the skin's own ramp: the best rung. The warm shade is what makes it skin; the third tone
  falls in small pieces under the jaw and at the far temple.
- D, four tones: hard to tell from C at this size. The fourth tone is a few slivers.
- E, the marks by hand: the dark at the socket's inner corner and under the nose help a great deal, and they are
  what gives the nose a place from the front. The shines read as stickers, and all of it is wrong the moment the
  head or the light moves, since it is painted on the head.
- F, blended: the cheek and jaw turn smoothly, and the picture stops being Neomod. Soft skin beside hard-edged
  eyes, hair and glasses is two media in one face.

**The skin's ramp needed no engine change, up to three tones.** With the skin a role (`jobs-skin`) and
`shade = "jobs-skin-shade"`, the engine reads the second tone from the role named, the third from
`jobs-skin-shade-shade`, and the shine from `jobs-skin-shine`. A fourth and fifth tone cannot be named: the
engine steps them from the third. A skin given as hex, as `[template.jobs]` gives it, has no roles to find, so
the ladder's rows C to F lay `skin = "jobs-skin"` over the casting.

**Cost** (a debug build, so every number is high):

- Reading a movie with one head: about 1.6 to 2.0 s cold, 36 ms after an edit that leaves the head alone.
- The first picture of a head: about 12 s, nearly all of it lifting the hair's and the beard's art onto the skull.
  It is paid once a head and kept.
- A warm head at rest: about 3 ms (nine heads and two flat figures paint in 31 to 41 ms).
- A warm head turning: about 14 ms a frame, 11 of it the plan.

### What the engine could not do, besides the fakes

- **Art and slabs are cut at the member's own size.** Art's curves are flattened to a quarter px of the member's
  px, and a slab's path once at load, whatever size the member is drawn at. This head is 47 px tall as written and
  drawn ten times that, so a mouth is four straight pieces. The rims are written as thirty-sided rings to hide it.
- **A limb cannot be art.** The brows are the flat limb's outline rebuilt as a path in Bingo, the round ends each
  one cubic.
- **Two lofts one inside the other paint through each other in stripes.** The neck inside the collar did; the neck
  now starts inside the rim. A short loft under the rim (the collar's body) draws as stripes with the ground
  between them for a reason not found, and is left out: the mock collar is its rim alone.
- **A use's `opacity` fades its shapes one by one**, so the half-opacity flat head shows its layers through one
  another. It still shows where the outlines fall.
- **A flat use is painted under a mesh at its own depth.** The half-opacity flat head had to be given
  `depth = -400` to lie over the head in depth.
- Bingo has no `asin` or `atan`; `angle()` of a point stands in for both.

## Round 2: six heads as busts, with a written side

Drawn on 2026-12-09, after `#surfaces` landed and the `#head-side` sketch was corrected (both in
`notes/liven-method.md`). The set is six: Jobs and Lincoln from their approved flat templates, unchanged, and King,
Monroe, Kahlo and the Mona Lisa proposed in the flat rig's params. Likeness is from general knowledge; nothing was
traced or copied.

### What was built

- **The side from landmarks.** Round 1's seven side params and `zfr`, `znp`, `zbk` are gone. Each landmark is a
  depth as a share of `head` from the ear's axis: `fore_z`, `brow_z`, `root_z`, `lip_z`, `chin_z`, `throat_z`,
  `jaw_z`, `nape_z`, `occ_z`, `cheek_z`, with `nape_y` and `occ_y` for the two heights the front does not give. A
  ring takes its width from the front outline and its front and back from the side's two lines; below the jaw's
  corner the back line is the jaw's underside to the throat.
- **What the first draft lacked,** added after the user said the six read alike in profile: each lip's own
  fullness (`lip_up_z`, `lip_low_z`), the chin's ball (`chin_ball`), the forehead's curve (`fore_round`), the
  nose's reach, tip and bulb (`nose_out` to twice its first range, `nose_tip`, `nose_arch`, `nose_bulb`), and the
  hair's volume at the top, sides and back (`hair_top`, `hair_side`, `hair_back`, swells on the hair's shell).
- **A neck and a yoke,** two lofts under a group `bust`, the head still a part with its joint at the neck's top.
  The neck's front runs pit to throat and its back seventh vertebra to nape, then on inside the skull. The yoke is
  cut level below the shoulder's point. The whole bust turns as one.
- **Hair and beard as lines on the surface.** The hairline is ten points (`hl_c`, `hl_r`, `hl_t`, `burn` and
  fixed points round the ear and nape) and is the hair shell's region. The beard's lines are the sideburn's foot,
  cheek line, lip line, chin and `beard_neck`; a short or full beard and the chin curtain are shells cut by `op`,
  a mustache a shell of its own (`stache_h`, `stache_w`).
- **Worn things.** A collar is a shell on the neck; a dress is a shell on the yoke below `neckline`; `yoke =
  "bare"` paints the yoke in skin. `extras` adds `curls` (lofted puffs), `crown` (a banded loft and three flowers)
  or `veil` (a second shell and two falls of hair).
- **Not in the flat rig, admitted here only:** `brow_join`, `lip_fill`, the hairline's shares and the three
  extras. `props/individual.toml` is untouched.

### The movies

- `six.liven`: the six at front, three-quarter and profile.
- `profiles.liven`: the six profiles in a row, the sheet to judge distinctness on.
- `bust.liven`: Jobs and Monroe at 0, 45, 90 and 180 degrees.
- `lines.liven`: Lincoln and King with the hairline (gold), cheek and lip line (turquoise) and neckline (pink).
- `landmarks.liven`: Lincoln and King in profile with the landmarks as balls.
- `headings.liven`, `light.liven`, `turning.liven`: round 1's, redrawn on the new member with nothing changed in
  them, as a check that Jobs's front survived.

The index sheet is small; each new movie is also drawn at full size in `out/r2/full/`.

### What the sheets show

- **The profiles now differ.** Lincoln: sloped forehead, heavy ridge, long arched nose, jutting bearded chin.
  King: round forehead, short broad nose, forward lips, soft chin and a full throat. Monroe: upright forehead,
  small upturned nose, full lips, small chin, long neck. Kahlo: straight nose, level brow. Mona Lisa: the highest
  and roundest forehead and a receding chin. Jobs: thin lips, pointed nose.
- **Noses are cones.** Every tip is a point; `nose_bulb` rounds it only a little. The nose is one loft from base
  to root and has no nostril wings, no tip ball and no columella, which is where a broad nose and a button nose
  differ from a long one.
- **Lips are a bump, not lips.** In profile the two lips merge into one mass (King's reads as a bill), because
  they are relief on the skull's rings and the rings are 35 for the whole head. The mouth wants a form of its own
  or far more rings where it sits.
- **Jobs** holds from the front. His stubble is still not visible.
- **Lincoln** has his boxes. The top swell gives his hair a peak, which is wrong; his cheeks are not hollow enough
  and the beard climbs too high on them.
- **King** is calmer and nearer than the draft (heavy lids, level brows, a thin mustache, cropped hair with a high
  line) but is not yet him: the face's lower half wants more width against the forehead, and the eyes, the nose's
  wings and the lips are the generic rig's.
- **Monroe** is still any blonde. What is hers is not drawn: the side-parted wave over the brow, the lowered lids
  with a drawn line, the parted smile, the halter. The curls are lumps.
- **Kahlo** holds. The braid is a banded tube, the flowers are balls.
- **The Mona Lisa** is nearer: a long oval, the high bare forehead, heavy lids, the small smile, the veil's edge,
  hair that falls and waves to the shoulders. What is missing is everything soft, the modeling at the mouth's
  corners and eyes, and her turn of body.
- **The neck** joins under the jaw and at the nape from every heading. It stands too upright; from behind the
  hair stops at the ears' level and the nape is bare.


In the order they should be retired.

1. **Hair as color on the skull.** Stands for a head of hair with a hairline, a thickness and an outline of its
   own. The flat `receding` path's own points are laid on the surface as toned art, and behind the hairline the
   region is carried round the ear and the back by hand. The engine would have to cut a second surface along a
   line written on the first (a hairline), or let a loft's radius be masked by a region. What goes wrong: the hair
   has no thickness, so the head's outline is the bare skull's and smaller than the flat head's; the nape and the
   line round the ear are straight; the hair's light is a sliver at the pole.
2. **The nose with no mark.** Stands for the flat nose's one mark in a deeper skin, which is the nose from the
   front. Here the nose is a form and shows by its shade alone. The engine would have to draw a form's shade on
   the surface behind it (a cast shade, fake 4), or keep an edge where a form turns from the eye. What goes
   wrong: at heading 0 the nose all but disappears.
3. **The beard by where it lies seen from the front.** Stands for stubble: the flat band less the flat bare face,
   each point of the flat line laid on the surface at the angle that puts it where the flat rig has it from the
   front, in one flat tone. The engine would have to offer a scattered pattern on a region of a surface, and the
   rig a beard line written for the side as well. What goes wrong: a strip 2 px wide at the flat face's edge is
   30 degrees of the head's side, so in profile the beard covers the cheek to eye level; and one tone reads as a
   mask, not stubble.
4. **Cast shade, by hand** (rows E and F, `cast = 1`). Stands for the shade one form casts on another: the nose
   on the cheek, the brow on the eye, the lower lip on the chin. Each is a patch of art in the skin's shade. The
   engine would have to cast a mesh's shade onto another mesh, or onto itself, under the scene's light. What goes
   wrong: the patches are fixed to the head, so they are right for one heading under one light.
5. **Occlusion, by hand** (rows E and F). Stands for the dark where two forms meet: the socket's inner corner,
   the nostrils, the ear's bowl, behind the ear. Art a tone under the shade. The engine would have to darken a
   surface where another stands close to it. What goes wrong: fixed to the head, which is nearly right, since
   these move little with the light; they are the best value of the three by-hand kinds.
6. **Shine, by hand** (rows E and F). Stands for the light's shine on the forehead, the nose's ridge, the
   cheekbone and the lower lip. Art in a lighter skin, beside the mesh's own `shine` cap. The engine's cap is one
   place a mesh; it would have to place a shine by the surface's curve, so a ridge and a ball each take one. What
   goes wrong: they read as stickers and do not move with the light.
7. **The chin's shade on the neck.** The flat rig's own translucent band, laid round the neck as art. It stands
   for the jaw's cast shade and is retired with fake 4.
8. **The glass in the glasses.** Two thin white slabs at 11 percent. From the side a lens is a dark disc against
   the ground. The engine has no glass.

### Faked in round 2

- **Missing brows** (the Mona Lisa): brows painted in the skin's color. The rig would take `brows = "none"`.
- **Painted lips** (`lip_fill`): flat art in the lip's color over the mouth. Lips with volume are a form.
- **Joined brows** (`brow_join`): a rectangle of art across the nose's root.
- **The braid:** a banded loft on an axis of numbers. The engine would bend a lock round its host.
- **Curls, flowers and falls of hair:** lofted lumps placed by numbers, not grown from the hairline.
- **The veil:** a second shell with `opacity`. Its order against the hair under a camera is not proven.
- **Hair at the nape and a collar across neck and yoke:** each shell stops where its host ends, since a shell
  cannot cross from one loft to the next.
- **A region by formula:** each line is a `d` string built with `join` and a Catmull-Rom helper.
- **The neck's turn:** none. The bust turns as one piece.

## Round 2, reviewed (2026-12-09)

The user: King and the Mona Lisa "don't capture the people at all". Lincoln's nose was large but *round*, a broad
fleshy tip, not a cone; King's broad nose, wide at the wings with a low bridge, is not drawn either. "All these
faces seem to have the same basic structure, and I think that's a weak point": the face's architecture needs the
control the flat rig sketched for it. Noses and mouths need work, hair is "still very weak", and there are no
teeth.

Answers to the questions below: (1) not yet refinement, the engine must do more first; (2) yes, the nose and the
mouth each become a proper form; (3) the engine's gaps get an arc, run before round 3 (`#face-forms` in
`notes/liven-method.md`); (4) for King and Monroe: the shape of the head and face, the nose, the mouth, the hair
and the teeth.

The user showed photographs of Lincoln, King and Monroe in the conversation to make these points. None is in the
tree, and none is to be traced or copied; what is taken from them is the list above, in words.

## Questions for round 3

1. Are the six profiles now different enough in kind, so the next round is refinement, or is a control still
   missing?
2. The nose and the mouth: give each a proper form (wings, tip and columella; two lips) in the member, at the cost
   of more rings and shapes a head?
3. Which of the engine gaps become an arc before round 3, and which are worked round for one more round?
4. Monroe and King: which two or three features should the next round spend itself on for each?

## Questions for round 2

1. Is heading 0 near enough to the flat face to go on from, or must the nose's mark and the hair's thickness be
   answered first?
2. Which rung is the house's? C looks right to me: hard tones, the skin's own warm ramp, and the occlusion marks
   of E without its shines.
3. The neck: keep the flat rig's width from the front, or give the head in depth a wider one and let the flat
   figure's neck differ?
4. The beard: accept one written for the front, or give the rig a beard line for the side?
5. Should the side-view params be settled by eye on a neutral head before Jobs is judged at 90 degrees?

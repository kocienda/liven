# lighting

## The question

Does the lighting plan of `briefs/liven-lighting-plan-brief.md` read as one light across Neomod: a panel, a scene, a figure in depth, a face and a room?

What would answer it: the sheet the brief asks for in [B13], on which a prop on a panel and the same prop in a scene are plainly the same drawing under the same light; the depth mannequin turned all the way round has its shade where one light would put it in every view, with no view in one tone; one approved face takes the light's shade at some amount without turning homely, and its hat stops reading as a headband; a room is lit by its window and a lamp and is never gloomy; and a figure far off is told from a figure in shade.

The plan being judged is the brief's decisions [B01] to [B12]. This spike draws them; it decides none of them.

## References

None. No outside picture was used. Three cast members are our own, copied in so the spike reads nothing outside its folder:

- `props/mannequin.toml`: the depth mannequin of `spikes/depth-mannequin/`, its skeleton, walk and view unchanged, its tones and shapes rewritten for one light (below).
- `props/individual.toml`: the individual of `spikes/target-frames/` as it stood after round 9, unchanged.
- `props/plant-scene.toml`: the built-in `potted-plant` of `Sources/LivenKit/Styles/neomod/props/`, with its five `shadow = true` turned to `false` and nothing else changed.

## Round 1

Drawn 2026-12-05. Five movies, 26 stills. The light is from the upper left in all of them, the manner's own ([F01] of the brief), and well toward the viewer.

### What each movie tries

- **`prop.liven`** ([B03], [B04], [B08]): the built-in potted plant three ways. `panel`: as it is today, on the style's ground with the style's hard shadow. `scene`: the same drawing in a room that states its light, with no panel shadow and a contact shadow, an ellipse in the floor's own deeper tone, lying to the right of the pot. `scene_light_right`: the scene's light from the upper right, so the plant's shade side and its contact shadow change sides.
- **`turnaround.liven`** ([B02], [B06], [B08]): the mannequin at eight yaws, on a floor against a wall. The rule drawn: **every solid is lit, with its shade on the side away from the light and a hard edge between.** On a limb that is a strip down its right, whichever way the limb lies. On a block of the trunk the edge is at the block's corner: of the two faces that show, the left is lit and the right is in shade once it has turned from the light, and while the right face still faces the light the edge crosses it and settles as a narrow strip at the block's right. On the head it is a crescent at the lower right. A far limb, behind the body, is whole in shade. An arm before the body throws its shade on the block behind it, and the nose on the face. The neck is in shade, under the chin. Then four stills, `third_045` to `third_315`, with a third tone: a far limb keeps a shade side of its own, one tone deeper.
- **`distance.liven`** ([B02]): three mannequins, near, middle and far, outdoors. `facing_only`: all three in the same two tones. `with_distance`: the middle and far figures, their contact shadows and the ground under them pulled toward the scene's sky by 0.3 and 0.55.
- **`room.liven`** ([B04], [B05], [B09]): a room with a window in its left wall as its light. `daylight`: the back wall a flat lighter tone as far as the daylight reaches, with a hard slanting edge; the far end of that wall and the wall the window is in one tone dimmer; a lighter patch on the floor; the plant, the figure and the sideboard each with shade on the right and a contact shadow. `lamp_on`: the lamp on the sideboard lit, tinting the wall near it in two flat steps and the sideboard's top under it.
- **`face.liven`** ([B07], [B08]): the individual cast as Lincoln in the stovepipe, large. `none`, the approved face. Then the light's shade as a wash of a deeper tone of his own skin (`#a86f4c` over `#d9a47e`) in five places: the brim's cast shade across the forehead, the sockets under the brow ridge, the nose's shade on the cheek, the plane down the face's right side with the hollow under the cheekbone, and the beard's shade on the neck. `hard_low`, `hard_mid`, `hard_full`: hard-edged, at 0.22, 0.45 and 0.75. `soft_low`, `soft_mid`, `soft_full`: the same places soft-edged.

### What the sheet shows

Looked at: the index, each movie's sheet, and four stills of the face at 900 px.

**Reads as one light**

- **The plant on a panel and in a scene are the same drawing.** Nothing about the plant changed but its shadow, and it sits in the room as if drawn for it. The contact shadow in the floor's deeper tone is enough to stand it on the floor. With the light from the right the mirrored plant and its shadow on the left read at once, beside the window.
- **The turnaround.** Every view has two tones, the back view among them, which was one tone in the depth mannequin's round 1. The corner rule gives the three-quarter views the same "block turned" reading they had before, and now the lit face is always the left one, so the eight views look lit by one lamp rather than each lit from its own front. Facing away from the light (`yaw_045`, `yaw_090`) the chest goes into shade, which is right and is also the dullest pair of views.
- **A far limb in shade reads as far** without the old `steel`. The limb strips do more than expected: a leg is a column, not a bar.
- **The contact shadow** in the floor's tone, lying right, is plain at every yaw; the black disc at 0.4 never was.
- **Distance against facing.** In `with_distance` the far figures are pale and gray and still have their shade on the right: the two causes of tone stay apart, as [B02] says. In `facing_only` the far figure is a small near figure.
- **The room is not gloomy.** The dimmest tone in it is the wall the window is in, and it is still a warm tan. The slanting edge of daylight on the back wall says where the light comes from more than anything else in the frame. The lamp's two flat steps read as lamplight with no gradient on the wall.
- **The brim's shade makes the hat a hat.** At every amount and with either edge, a band of deeper skin under the brim puts the forehead inside the hat. In `none` the hat band reads as the headband the user's wife saw.

**Weak, or not settled**

- **The third tone is too quiet to judge.** `#948c76` under `cream-shade` on a far limb's right edge can be found if looked for. It neither helps nor hurts as drawn. A real test wants it deeper, or used for the whole far limb.
- **On the face, only the brim is clearly right.** The plane down the right side reads at `hard_mid` and up, and helps. The hollow under the cheekbone reads as a crease at `hard_mid` and a scar at `hard_full`. The nose's shade is a small mark beside the nostril that says little. The sockets barely change the face at any amount, since the approved face already has a socket tone. The soft cheek hollow reads as a blush or a bruise.
- **Hard against soft.** Hard at `low` is subtle and clean and is the nearest to the manner. Soft reads gentler at `mid`, but its marks have no shape, so they say less about form. Neither `full` is wanted on this face.
- **A wash drawn over a finished face is the wrong place for it.** It lies over the brows, the lids and the eyes' whites, and over hair it turns paler, not darker. The shapes were kept off those by hand. The verdict on the face's shade should allow for that: drawn under the features, from the skull's own planes, it would be cleaner than this.
- **The distance bands are stripes.** Three flat bands of ground with hard edges read as a striped field. The pull itself works on the figures.
- **The lamp does nothing to the figure or the plant.** Only the wall and the sideboard take its tint. Whether a lamp should tone a figure is the brief's last open question and was left alone.
- **Shade on a rounded block.** The chest's shade strip at `yaw_000` and `yaw_180` is a straight band inside a rounded block; it reads as a panel line as much as shade.
- **The mannequin on a pale wall** (the room) loses its lit side into the wall. A scene's wall and its figures want a tone apart, which is a rule about scenes and not about light.

### The answer so far

Yes for bodies, props, floors and rooms: [B03], [B04], [B05], [B06], [B08]'s contact shadow and cast shade, and [B09] all draw as one light, and none needed more than two flat tones and hard edges. [B02] holds on the sheet: facing and distance are told apart. On skin ([B07]) the brim's cast shade is a clear yes; the shade that models a face is not shown to work yet, and the fake is partly to blame.

### Questions for the user

1. Does the turnaround read as one light to you, and is a chest in shade when the figure faces away from the light (`yaw_045`, `yaw_090`) acceptable, or should the light sit nearer the viewer so a front is nearly always lit?
2. The third tone: drop it, or draw it again deeper so it can be judged?
3. On the face: is `hard_low` about the right amount for the default? And of the five places, keep the brim and the side plane and drop the cheek hollow and the nose's shade, or try them again drawn under the features?
4. Hard or soft on skin?
5. Should a lamp tone a figure near it, or only the planes?
6. Does the contact shadow lean far enough, and is one ellipse enough, or should a figure in a beam throw a longer shadow across the floor?

## After round 1

The user's review of round 1 (2026-12-05):

- The sheet as a whole: "All are pretty good... except face. That needs work. Those shadow bands are entirely unconvincing."
- 1, the turnaround and a chest in shade facing away from the light: "We're not going for super realism, so at this stage, when lighting a mannequin, I think we can move ahead."
- 2, the third tone: "draw again deeper".
- 3 and 4, the face, hard or soft: "the bans are not convincing. Is doesn't look like lighting. It looks like a bug. Need another round. Neither is good. Needs to be quirky/jaunty in some way and not look like a bug or glitch."
- 5, a lamp and a figure: "I kinda like how quirky and semi-real this turned out. Let's go with only the planes."
- 6, the contact shadow: "It is good enough. As above, kinda quirky, and in a good way. Let's go with it."

Settled by these: the mannequin's rule of shade as drawn; a lamp tones planes only, never a figure ([B09], and the brief's last open question); one ellipse leaning away from the light is the contact shadow ([B08], and the open question of how far it leans). Soft shade on skin is out, with the hard bands: the brief's open question of the wash's edge is answered "neither as drawn".

## Round 2

Drawn 2026-12-05. Two things changed: the face, and the third tone. `prop.liven`, `distance.liven` and `room.liven` are as they were.

### Why round 1's face read as a bug

Looked at again with the user's words: the brim's shade was a stripe level with the brim, so it read as a second hat band; the washes were see-through and darkened twice where two crossed, which made a square patch at the temple; over hair and beard a wash of a skin tone turned them paler; and the small marks (the cheek hollow, the nostril) had the shapes of blemishes, not of anything a light does. Nothing in it had an angle, and the manner's jauntiness is "an angle, a light, a shine … or a swoop" (`docs/neomod.md`).

### What round 2 draws

`face.liven`, six stills. The shade is now **one bold shape with an angle to it, in one flat deeper tone of the skin, hard-edged, and never more than one shape deep**.

- `none`: the approved face.
- `wedge`: the brim's shade as a wedge, a few pixels at the left temple and down to the brow at the right, its edge one slanting sweep. It says a brim and it says the light is at the left.
- `swoop`: the wedge carried round and down the face's right side to the beard, tapering to a point along the beard's edge: one sickle, the manner's swoop.
- `swoop_nose`: with the nose's shade, a clean triangle from the bridge out to the right, and the beard's shade on the neck, a wedge deeper at the right.
- `split`: the bold version. The face's whole right side, from the nose's ridge, in the shade, joined to the brim's wedge.
- `shine`: `swoop_nose` with the manner's shine, two diagonal bands, on the hat's upper left, so the hat reads the same light.

The tone is a veil of a deep sienna (`#5a2e14` at 0.26), which gives `#b98763` on this skin, the skin's own deeper tone, and can only darken: a brow, a lid or hair under it is not turned pale.

`turnaround.liven`: the third tone drawn deeper. A far limb is now `#b3ab93` on its lit side and `#7c7561` on its shade side, where round 1 had `cream-shade` and `#948c76`.

### What the round 2 sheet shows

Looked at: the index, the face's and the turnaround's sheets, and three of the face's stills at 900 px.

- **The wedge reads as a shadow, not a stripe.** The slant does it: nothing in a hat is slanted that way, so the eye takes it for light. It is the least that makes the hat a hat.
- **The swoop is the one that looks drawn on purpose.** One sickle from the left temple round to the beard gives the forehead its curve and the face its right side in a single shape, and it has the manner's swoop in it.
- **The nose's triangle is the best single mark on the face.** It gives the nose a ridge and a side, which the approved face's flat nose did not have, and a triangle is plainly a choice. `swoop_nose` is the still I would pick.
- **The split is bold and reads as a poster.** It is unmistakably light, and it puts an eye and half the mouth in shade, which changes his expression: graver, and less gentle. It may suit a dramatic shot and not a default.
- **The shine on the hat** ties the hat to the light. On black it is strong at 0.7; it would want to be quieter.
- **The third tone now reads.** In `third_045` to `third_315` a far leg and a far arm are plainly behind, and the figure has more depth than in two tones. The far limb's shade edge in `#7c7561` is nearly an outline at this size, which is a little heavy.
- Still weak on the face: the beard's shade on the neck sits under a shade band the approved neck already has, so the neck has three tones; and all of it is still drawn over the features, by hand, for this head at this size.

### The answer so far

Bodies, props, floors and rooms: settled by the user's review of round 1. On skin, [B07] changes: the light's shade on a face is not a wash at an amount but a few bold cut-paper shapes, each with an angle, in the skin's one deeper tone. "Amount" becomes how many of the shapes are drawn (the brim's wedge; the swoop; the nose's triangle; the split), not how dark they are.

### Questions for the user

1. Does the face now read as light and not as a bug? Which still is the default: `wedge`, `swoop` or `swoop_nose`?
2. Is `split` wanted at all, as the strong setting a dramatic shot asks for?
3. The shine on the hat: keep, quieter, or drop?
4. The third tone as drawn in `third_*`: adopt it for a figure in depth, or stay with two tones?
5. Is the sheet ready to graduate (a "Light" chapter in `docs/neomod.md`, the mannequin's tones, and the engine briefs from the Faked list), or does the face want a round on a second person, a woman with no hat and no beard, first?

## After round 2

The user's review of round 2 (2026-12-05):

- 1, the face and its default: "So much better! I actually like `shine:swoop_nose`. I think that's the Neomod-style quirkiness I'm looking for! Yes, the stripes might be a little strong, but not by too much!"
- 2, `split`: "as the stroing setting... sure."
- 3, the shine on the hat: "Just a little quieter. Make this a knob we can tune."
- 4, the third tone: "gimme the third tone".
- 5, graduating: "This is almost ready. Let's do one more round for a woman with no hat and no beard, as you suggest, so we can be sure."

Settled by these: a face's default light is the swoop, the nose's triangle and the shine (`shine` in `face.liven`); `split` is the strong setting; the shine's strength is one knob; a figure in depth has three tones.

## Round 3

Drawn 2026-12-05. Three changes, and one new movie.

- **The shine is a knob.** `SHINE` in `face.liven`'s block, 0 to 1, is the opacity of the two bands in `black-shine`: 0.7 in round 2, 0.5 now. It is the one number to turn.
- **The third tone is the mannequin's own.** `far_lit` and `far_shade` default to `#b3ab93` and `#857e69` (the shade edge a step lighter than round 2's `#7c7561`, which was nearly an outline). `turnaround.liven` is eight stills again, all in three tones, and the figures of `room.liven` and `distance.liven` take it; the two pulled figures of `distance.liven` have the third tone pulled toward the sky with the rest.
- **`woman.liven`**, the second face: the individual's woman, in a bob, no hat and no beard. `none`; `swoop`; `swoop_nose`; `split`. With no brim, her hair is what throws the shade: a wedge under the fringe, thin at the left temple, carried round the parting and down the right side of the face to the chin, as one sickle. Her nose's triangle is smaller, as her nose is. There is no `shine` still, since the rig's bob already wears the manner's shine at its upper left.

### What the round 3 sheet shows

Looked at: the index, the woman's and the turnaround's sheets, and three stills at 900 px.

- **The rule carries to a second face with nothing shared but the rule.** On her the swoop reads at once as the hair's shade and the turn of the cheek, and it is the same shape as his: thin at the left temple, deepest at the upper right, a point at the jaw. Nobody would call it a stripe or a glitch.
- **It does not turn her homely.** The shade stays off the middle of the face: both eyes, the mouth and the blush on the lit cheek are untouched in `swoop` and `swoop_nose`. The face is rounder for it, not older.
- **The nose's triangle works small.** On a button of a nose it is a tick of shade, and still plainly a triangle and a choice.
- **`split` holds as the strong setting** on her too: a poster's face, one eye in shade. Half her smile goes into shade with it, which is the cost, as it was on him.
- **The hat's shine at 0.5** is a glint and no longer two stripes. It reads as the same light as the rig's shine on her hair, which was drawn long before this spike: the manner already agreed with itself.
- **Three tones on the mannequin** read in every view where a limb is behind the body, and the lighter shade edge no longer outlines the far limb.
- Weak: on her the swoop's upper edge runs close under the fringe for its first third, where it is only a few pixels deep and reads as a thicker hairline rather than shade; it wants to start a little deeper. Her neck keeps the approved band and takes no shade of the light's, so the neck is the one place the two faces differ in kind.

### The answer

Yes. The plan reads as one light across a panel, a scene, a figure in depth, a room and two faces, with these changes to the brief's decisions:

- [B02] and the first open question: a figure in depth has **three tones**. A far limb's lit side sits a little under the body's shade, and its shade side is one tone deeper.
- [B07]: the light's shade on skin is **not a wash at an amount**. It is a few bold cut-paper shapes, each with an angle, in the skin's one deeper tone, hard-edged, never two deep: the **wedge** a brim or a fringe throws, carried round as the **swoop** down the side away from the light; the nose's **triangle**; and the **split** as the strong setting. The default is the swoop and the triangle. Soft is out.
- [B08]: the contact shadow is one ellipse in the floor's deeper tone, leaning away from the light.
- [B09] and the last open question: a lamp tones planes only, never a figure.
- New: the **shine** answers the light on a face's hat or hair, and its strength is one knob.
- The chest in shade when a figure faces away from the light stands.

### Questions for the user

1. Is the woman's face under the swoop and the triangle right, and is the spike ready to graduate?
2. On graduating: the "Light" chapter of `docs/neomod.md`, the mannequin's tones handed to `spikes/depth-mannequin/`, and the engine briefs from the Faked list. One brief for the scene's light and a second for a face's shade from the skull's landmarks, or one for both?

## After round 3

The user's review of round 3 (2026-12-05): "For the woman, the `swoop` by itself is best. `swoop_nose` and `split` are too much. I think *plain* `swoop` is the right amount of lighting quirkiness I want for this style. Let's go with this. Spike closed."

So the last word on a face: **the default is the plain swoop**, and with it the shine where a hat or hair has one. The nose's triangle and the split are out. Asked whether they stay as stronger settings, the user answered (2026-12-05): "drop the nose's triangle and the split from the style." So a face has the swoop and nothing stronger; the stills `swoop_nose`, `split` and, on Lincoln, the triangle inside `shine` are kept here only as what was tried.

## Closed

Closed 2026-12-05 after three rounds. Where the findings went:

- **The plan as settled:** `briefs/liven-lighting-plan-brief.md`, its section "Outcome", which says what each decision became.
- **The manner's rules:** the "Light" chapter of `docs/neomod.md` (and its copy, the style folder's `manner.md`), written from that section.
- **The mannequin's tones:** `props/mannequin.toml` here is the depth mannequin lit; `spikes/depth-mannequin/` takes its tone functions and shapes in its own round 2.
- **The engine's needs:** the Faked list below, written as two briefs: `briefs/liven-scene-light-brief.md` and `briefs/liven-face-swoop-brief.md`.

The drawings stay here as reference: `face.liven`'s `swoop` and `shine`, `woman.liven`'s `swoop`, the turnaround, the room.

## Faked

Each thing done by hand because the engine cannot do it, and what the engine would have to do instead. This list is the material of the engine briefs of [B14].

| Fake | How it was done | What the engine would have to do |
|---|---|---|
| A scene's light | There is none. The direction is numbers written into the mannequin's block (`LOFF`, `CAST`, the 0.8 and 0.3 of `rl`) and into each movie's hand-drawn shapes | A movie's or a shot's light: a sky, a direction and an amount, readable in a formula |
| The panel shadow off in a scene | A copy of the plant with every `shadow = true` turned to `false` (`plant-scene.toml`); `shadow = false` on every shape of every scene | Stating a light turns the style's shadow off for everything in the scene, a cast member's own `shadow = true` included |
| A prop's shade side from the right | The plant in a group at `scale = [-1, 1]` (`prop.liven`), which mirrors the whole drawing and would mirror any lettering | A two-tone body that picks its shade side from the light, or a mirror that a member allows |
| A limb's shade side | Each bar drawn twice: whole in its shade, then narrower in its lit tone and moved toward the light (`mannequin.toml`). 70 limb shapes where 20 would do | A `limb` or a bar that draws two tones with a hard edge, the edge placed by the light |
| A block's lit face | A lit rect clipped to each block, ended at the block's corner by a formula (`xr`) | A solid with faces that takes each face's tone from the light |
| A far limb in shade | A tone mixed by the limb's depth (`li`, `sh`) | "Behind the body from the light" worked out, or draw order by depth and a tone that follows it |
| A cast shade | A copy of each arm bar in the shade tone, moved away from the light, once for each block it may fall on and clipped to it (20 shapes); the nose's on the head the same way; the brim's on the forehead a hand-drawn band (`face.liven`) | One shape's outline thrown onto another from the light: the caster, the receiver and nothing else written |
| A contact shadow | An ellipse written beside each thing in a hex picked for that floor; on the mannequin a `floor_shade` param the movie must give | A contact shadow a thing on a floor gets from the scene, in the floor's own deeper tone, leaning by the light |
| A color's shade | Every deeper tone is a hex picked by eye: the floor's, the skin's wash, the maroon's lit top | A color's shade worked out in a formula (the brief's [F10]) |
| Tone by distance | Every pulled color a hex mixed by hand toward `#b9dfea`, seven params a figure (`distance.liven`); a built-in member cannot be pulled at all, since its colors are roles | A depth on a use or a group that pulls every color in it toward the scene's sky |
| Light on a plane | The back wall's lit part, the dim walls and the patch on the floor are hand-drawn polygons in hand-picked tones (`room.liven`) | A light that tones a plane by how it faces, and a beam from an opening cut by what it crosses |
| A lamp's light on a wall | Two discs clipped to the wall, and a patch on the sideboard, shown with the lamp by a `frame.opacity` (`room.liven`) | A lamp with a place that tints the surfaces near it in flat steps |
| Shade on skin | Washes drawn over the finished face in the frame's pixels, clipped to `abe/skull` and `abe/neck-skin`; they lie over brows, lids and eyes, turn paler over hair, and would not follow the head (`face.liven`) | A face's planes in the rig, under the features, toned by the light and an amount (the individual's brief, [B06]) |
| A soft edge | A gradient to clear on each wash, on a rect or a disc of its own since a path's gradient spans its `box` | A soft edge on a shade, if soft is chosen |
| A wash at an amount | A group's `frame.opacity`; overlapping washes in it darken twice, since a group's opacity is applied to each shape | A group's opacity applied to the group as one picture, or the light's amount |

Added in round 2:

| Fake | How it was done | What the engine would have to do |
|---|---|---|
| The skin's deeper tone | A veil of `#5a2e14` at 0.26 over whatever is there, so it darkens hair and brows a little too (`face.liven`) | A shade drawn under the features in the skin's own `-shade`, worked out from the skin's color |
| The shade's shapes | The wedge, the swoop, the triangle and the split are each a path typed for this head at this size and tilt | Shapes worked out from the skull's landmarks and the hat's fit line, which the rig already has, and the light's direction |
| A still's choice of shapes | A group a still, shown by `frame.opacity` from the time | Nothing; a param of the use would choose |

Added in round 3:

| Fake | How it was done | What the engine would have to do |
|---|---|---|
| The shine's knob | A `let` in one movie's block, read by the bands' `frame.opacity` (`face.liven`) | The light's shine as an amount a scene or a use states, read by every shine in it |
| A third tone at a distance | Two more hand-mixed hex a far figure (`distance.liven`) | The distance pull applied to every tone a member works out |
| A second face's shapes | Typed again from scratch for her head (`woman.liven`); nothing of his carried over | The wedge and the swoop worked out from what stands over the forehead, a brim or a hairline, and from the skull |

What fought the drawing, apart from the fakes:

- `n` is refused as a `fn`'s parameter ("a name Bingo has"), with nothing in `liven bingo` listing the names taken.
- A path's gradient runs across its `box`, not the path's own bounds, so a gradient on a path written in the frame's coordinates is nearly flat.
- A `clip` to a member's shape (`abe/neck-skin`) clips to the whole shape, the part hidden under the beard and the collar included; there is no clip to what shows.
- A sheet draws a still no larger than 360 px on its longer side, so the room is 360 by 225 on its own sheet and smaller on the index. The face and the turnaround are a still a picture for that reason.

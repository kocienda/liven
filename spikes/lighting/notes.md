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

What fought the drawing, apart from the fakes:

- `n` is refused as a `fn`'s parameter ("a name Bingo has"), with nothing in `liven bingo` listing the names taken.
- A path's gradient runs across its `box`, not the path's own bounds, so a gradient on a path written in the frame's coordinates is nearly flat.
- A `clip` to a member's shape (`abe/neck-skin`) clips to the whole shape, the part hidden under the beard and the collar included; there is no clip to what shows.
- A sheet draws a still no larger than 360 px on its longer side, so the room is 360 by 225 on its own sheet and smaller on the index. The face and the turnaround are a still a picture for that reason.

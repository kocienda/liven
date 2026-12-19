<!-- tug-brief: f5e337f7 -->
# Turning flat members: light, drawn views, the sheet and the laptop

**Purpose:** Once a member turns on the engine's own keys, its light still says little of the turn, its front view is not the manner's drawing, there is no way to see one member at many vantages, and the laptop is not yet a finished member. This part does those four.

---

## Purpose {#purpose}

This is the second of two briefs written from `briefs/turning-members-brief.md`. Read that first, then `briefs/turning-slabs-brief.md`, whose keys this part builds on; their findings and decisions are cited here as labeled there. This brief carries steps 6 to 9 of the user's order. Its arc opens only after the first has landed and the user, having seen the laptop at the stop, says to carry on. What the user says at the stop may change what is written here, and this brief is edited then.

---

## Evidence {#evidence}

The direction brief's [F01] to [F13] stand, [F11] and [F12] most of all. What is this part's own:

**[F18] A flat `path` casts shade today only in the picture's plane.** A `path` with `cast`, `onto` and `reach` moves its caster's outline away from the light and intersects it with its receiver's in each frame, in the receiver's shade (`PathShape.reach`, `docs/liven.md`). The spike pushed the lid's outline along the light onto the base's top by hand, with `light_from` carried back through the turn into the laptop's own space (`LO`, `shadeOf` in the member). **(verified, read from the member and `CLAUDE.md`)**

**[F19] The spike's shade is held to 1.73 times the lid's height.** That is the manner's 30°, the least rise a shadow is cast from (`ContactShadow.leastRise`), and the shade is drawn in to nothing as the top turns from the light (`lk`, `lo`, `shadeOn` in the member). **(verified, read from the member)**

**[F20] The spike's shine is two limbs laid in the picture.** At one diagonal, placed toward the corner of the glass as drawn nearest `light_from`, shrunk as the glass narrows and clipped to it. Placed along the light's line from the glass's middle it sat mid-glass wherever the glass was narrow; toward the nearest corner it holds the upper left (`notes.md`, round 2). **(verified in the spike)**

**[F21] `liven sheet` draws members of the built-in cast together, and with `--faces` one style's face set.** Through `CastSheet` (`Sources/LivenKit/CastSheet.swift`), each member on its style's ground with its name; `--sizes` forces forms. It has no way to draw one member at many turns; the spike used movies with `each = 64`. **(verified, read from `CLAUDE.md` and the spike)**

**[F22] The spike's hinge, pose, gesture and small form are each a workaround.** The hinge is `lidP`, a rotation about the base's back edge by `open`; `[pose.closed]` sets `params = { open = 0 }`; the `type` gesture moves a part 1.5 px down the frame and a `frame.at` turns that into the base's normal as drawn; the small form is nine entries written again, the manner's known gap that a form cannot reuse the full form's parts. **(verified, read from the member)**

---

## Decisions {#decisions}

**[B20] One part's shade is cast on another's face in depth, as a veil.** The caster's outline is moved along the light onto the receiving face's plane and drawn over the details on that face, as `black` at about 0.2, clipped to the face. It is dropped where the face is seen at a grazing angle. A veil over the details fixes both faults of [F11]: the shade now tones the keyboard and trackpad, and it no longer reads as a second tone of steel. The reach stays held to the manner's 30° ([F19]).

**[B21] A shine is a key of a glossy face.** The manner's pair of bands, placed toward the light in the picture and clipped to its face, as [F20] found. It shows in three hard steps, full, half and none, by how squarely the face is turned to the light. Three steps and not a fade because the manner is hard-edged ([B07]); this answers [F11]'s "does not dim".

**[B22] A turned member casts one panel shadow, from its whole silhouette.** It replaces the four hidden faces and `shadow = false` on every drawn shape ([F11]). The member throws one shadow on the panel and none on itself.

**[B23] A member may give drawn views as corrections.** For a named vantage, a spin and a tumble, it gives the points that differ from where the turn puts them, and the engine settles onto them near that vantage. Any number of views, each weighed by how near the current view is to it ([B02]). The laptop's front view, taken from the built-in `laptop`, is the first; the spike's cos² of the spin times cos² of the tumble ([F12]) is the weight to start from and to be judged against the round 2 pictures.

**[B24] `liven sheet` draws one member at a ring or a grid of spins and tumbles.** It replaces the spike's movies with `each = 64` ([F21]) and is what the laptop is judged on from here.

**[B25] The laptop is written again on these keys as a new member beside the spike's.** In `spikes/turning-views/props/`, with the copy a test needs in a fixture ([B08]). It has a hinge as a part's joint with an axis and a param, its `screen` slot, its `closed` pose, its `type` gesture and its small form, each no longer a workaround of [F22]. The built-in `laptop` and `laptop-turning.toml` stay as they are.

**[B26] It is held to the spike's round 2 pictures by eye, then changed in two places.** First matched to `spikes/turning-views/out/r2/`. Then the lid's lower corners are rounded and the base's front corner radius is matched to the built-in's, the two unmeant differences of [F12]. The visible thickness is kept.

**[B27] Each step lands with its tests and its section in `docs/liven.md`,** and Neomod's `docs/neomod.md` with its carried `manner.md` takes whatever the shine, the veil and the one shadow change in the manner's light, the two held equal by their test.

---

## Open Questions {#open-questions}

- **What "grazing" is, as a number.** The angle at which a cast veil is dropped, and whether it drops at once or with the face's own showing. Settled by drawing the tumble through it and looking; the spike's `ln * 6` clamp is where it stood.
- **Where the shine's two thresholds fall.** Full, half and none by how squarely the face is turned to the light, and whether "half" is one band of the pair or both at half strength. Settled by eye on a sheet.
- **Whether the small form can reuse the full form's slabs.** The manner's known gap ([F22]). With a slab one shape the small form is far shorter either way; whether the gap itself is closed here is the user's call at the stop.
- **How a part moves along its own axis.** The `type` gesture's keys must sink into the base at any turn ([F22], and never seen turned, [F13]). Whether a gesture's `by` takes a third number in the part's space follows from how the first arc spelled a part's space.
- **Anything the user says at the stop.** This brief is edited then, before its arc opens.

---

## Non-goals {#non-goals}

- **A reflection.** The shine is a place chosen by rule toward the light, not a reflection of anything.
- **Soft shade or a gradient veil.** The manner is hard-edged ([B07]).
- **Shade as a second tone of the receiver's color under its details.** Tried in the spike and reads wrong ([F11]).
- **Lincoln's head, and closing the spike.** Part 2 still waits; the spike stays open.
- **Replacing the built-in `laptop` with the new one.**

---

## Exit {#exit}

**An arc**, `turning-light`, opened after `turning-slabs` has landed and the user has said to carry on. Its steps, in this order:

1. Light on a turned member: the cast veil on another part's face, the shine as a key of a glossy face in three hard steps, and one panel shadow from the whole silhouette.
2. Drawn views as corrections, weighed by nearness of view, with the laptop's front view from the built-in `laptop` the first.
3. `liven sheet` drawing one member at a ring or a grid of spins and tumbles.
4. The laptop written again as a new member beside the spike's: hinge, `screen` slot, `closed` pose, `type` gesture and small form; held to the round 2 pictures by eye, then the lid's lower corners rounded and the base's front radius matched to the built-in's.
5. `./check-tests` and `./check-looks`, and `just bench-bingo` if a `Bingo*.swift` file changed; then the pictures and a plain account of what worked, what did not and what could not be checked.

<!-- tug-brief: 59cdb8cb -->
# Real materials: light, scale, filtering and the pattern faults

**Purpose:** Round 3 of `spikes/material-patterns/` drew oak, marble and denim on the engine's own patterns. The caricatures and the dial work, but no real end reads as the real material. Give the engine what round 3 found missing: a light with a size, bounce, a surround to reflect and a tone curve; materials in real units with detail averaged rather than removed; the eight pattern faults; and a swatch stage to judge on. Round 4 is then drawn on that engine.

---

## Purpose {#purpose}

After round 3 the user said: "None of them are really great. I'm not ready to approve any." They asked what other engine gaps would help, and took every recommendation: "All sounds good. I take your recommendations." They asked whether the engine work could start before the cage arc lands, rather than wait for it.

So this brief carries the engine work from `spikes/material-patterns/notes.md`, under Faked, in two lists: "Found in round 3", the pattern faults, and "Seen beyond the patterns, after round 3", the gaps in light, scale and shape. The user ranked these largest: a light with a size, bounce and a surround to reflect, then real units. The materials are drawn again afterward, as round 4 of the same spike, by `briefs/material-patterns-brief.md`, and not in this arc.

---

## Evidence {#evidence}

**[F01] Every real end falls short for reasons in the engine, not in the tables.**
- Oak at 1 reads as ash or fir.
- Marble at 1 reads as veined white stone, not Carrara.
- Denim at 1 reads as carbon fiber.

Each material was tuned several times within the round. Full-size stills are `scratch/mp3-oak.png`, `mp3-marble.png` and `mp3-denim.png`, and the sheets are in `spikes/material-patterns/out/r3/`. **(verified, drawn and looked at)**

**[F02] Pores vanish wherever rings look like oak.** A pore's half-width is `poreWidth`, 0.12 of the ring's width, floored at 0.25 (`Sources/LivenEngine/Patterns.swift`, in both the shader and `PatternField`). At a 4 px ring a pore is under a pixel and fades to its mean. Rings wide enough to show pores read as pine. **(verified, read and drawn)**

**[F03] A flat-sawn face is a chain of arches, not one cathedral.** Rings are cylinders round the pith. A pith leaning toward the face puts one arch nose every ring-width-over-lean apart: 50 px apart at a lean of 0.08, and at 0.25 it reads as end grain. `lean` and `bend` move the pith; nothing tapers the rings into cones. **(verified, drawn)**

**[F04] A knot stops the rings rather than turning them.** The trunk's rings blend into a knot's over `knotFlow`, 2 rings, so they end at its edge where a real knot's swirl round it in an eye. A knot also has no check. Its `rise` shows no elongation below about 75°. **(verified, read and drawn)**

**[F05] Veins are even in place and in strength.** `swell` moves a vein's width, but nothing gathers veins into clouded bands or breaks a vein's strength along it. Warp either winds veins into contour loops or combs them into brushed lines. **(verified, drawn)**

**[F06] The weave has four faults.**
- **Stepped twill.** `twill_angle` is drawn "at the nearest whole step a row" (`Sources/LivenKit/MaterialPatterns.swift`), so a visible twill is a staircase.
- **Weft as stripes.** The weft shows as a stripe along each rib, never as scattered flecks.
- **No rib at a distance.** The whole weave fades with its thread, so between about 2 and 4 px a thread the rib goes to moiré, then to nothing.
- **A seam on a ball.** A weave laid by the surface's lengths does not close on a whole thread round a ring, so a ball shows a seam.

**(verified, drawn; the seam faced away in round 3 by turning the balls)**

**[F07] The light is a point, its shade fills to a flat sky, and polish reflects almost nothing.**
- `surface_lit` in `Sources/LivenEngine/Shaders.swift` has one Blinn highlight from a direction, between `litSharpest` and `litBroadest`.
- The shade's fill is `sky`, plus any `[[light.fill]]` directions (`Sources/LivenKit/SceneLight.swift`).
- `reflection` mirrors the sky above and the ground below along the eye's ray, and nothing else.

Every material carries one pinpoint highlight and reads as plastic. Highlights clip to a hard white disc, as on the marble ball. **(verified, read and drawn)**

**[F08] Pattern numbers are px of the member's own space, and a feature fades by its own size.** A feature is whole at 4 px of the picture and gone at 2 (`patternWhole`, `patternGone`). Oak's rings were drawn three times their real width to outlive the fade, which breaks oak's proportions: pores to rings, rings to board. Edges and the ramp are already averaged over the footprint. A field of fine features is not: a row of pores, or a twill's rib, disappears rather than leaving its tone. **(verified, read from `Patterns.swift`)**

**[F09] The rounds are judged unfairly.** They compare renders on a dark slate ground, under a point light, at sizes chosen by eye, with bright product photographs at unknown scale. Marble's ground grays partly by reflecting that dark sky. **(verified, drawn)**

**[F10] The running arc `cage-chart` touches different files.** It touches `CageChart.swift`, `CageSurface.swift` and the cage's `lay`, not the lit finish, the patterns or the light. Where the two meet is in how art and patterns on a cage are filtered, and nothing here changes that contract. **(inferred from `briefs/cage-chart-brief.md`; confirmed only when it joins)**

---

## Decisions {#decisions}

**[B01] One arc, its steps in this order: the light, then scale and filtering, then the pattern faults, then the swatch stage.**
- The light comes first because the user ranked it largest.
- Scale and filtering come before the pattern faults, because every fault's numbers are written in the units and judged under the filtering they settle.
- The swatch stage comes last, so it can show the rest.

None of these is a gate the user holds, so they are steps, not arcs.

**[B02] Every new term is off by default, and Neomod at `real` 0 looks exactly as it does now.** This covers the light's size, bounce, the surround and the tone curve. Each is a key a movie or a style states. A missing key gives today's picture, and `./check-looks` passes unchanged. Brief A ruled out a tone curve because it would change every Neomod look; as an opt-in key, it changes none. The same holds for every pattern change below: a table that writes none of the new keys draws as before.

**[B03] A light has a size.** The scene's light, and each fill, take a `size`, the angle the source subtends.
- The highlight is widened and softened to match it, a representative-point or wrapped-lobe area light in the lit fragment, not sampled.
- The light's shade (`LightShade.swift`) takes its soft edge from the same size where `soft` is not written.
- Size 0 is today's point.

**[B04] Bounce is light returned by the ground, read as a second fill from below.**
- Its color is the ground's, or the floor's a thing stands on.
- Its amount is the main light's times a `bounce` share.
- It fills the shade side with color rather than with a flat `sky`.

It is not global illumination, and nothing is traced.

**[B05] A surround is a few bright panels that polish reflects.** A light's `[[light.panel]]` entries each give:
- a way;
- a size;
- a brightness;
- a color.

Each panel is a soft-edged rectangle on the sphere round the scene. `reflection` and the coat read the sky, the ground and these panels along the reflected ray. A highlight from the main light and a panel's reflection are two different things, and both are drawn. There are no images and no environment maps.

**[B06] A tone curve is a key of the movie or the style, applied once in the lit fragment's encode.** It is a filmic shoulder that rolls bright light into white, never a hard clip, and it applies only to what the lit finish paints. Flat Neomod art is untouched even with the key set, so a lit thing beside flat art does not shift the flat art's colors.

**[B07] A material may be written in millimeters, and a member says how many px a millimeter is.**
- A material's `unit = "mm"` makes every length in its pattern (ring width, pore size, spacing, pitch, knot size and the rest) a length in millimeters.
- A member's `mm`, its px per millimeter at its written size, converts them. A use scales it as it scales the member.
- A material in px, the default, is read as today.

Oak's rings, pores and board then keep their true proportions at any drawn size, and the filtering, not the author, decides what shows.

**[B08] Fine detail is averaged over the footprint, not faded by its size.**
- When a feature falls below the pixel, its contribution to color, bump variance and gloss becomes its own mean over the footprint, kept where it lies.
- A row of pores becomes a darker band in the earlywood.
- A twill's rib keeps its diagonal sheen once its threads are gone.
- Marble's veinlets leave a faint cloud.

The fade between `patternWhole` and `patternGone` stays only for a feature with no mean of its own to keep. `PatternField`, the CPU copy, is held equal to the shader as today (`PatternFieldTests`).

**[B09] The rings get pores of their own size, a taper, and knots the grain flows round.**
- **Pores.** A pore's width is a length of its own, `pore_size`, not a share of the ring. Rows of pores fall under [B08].
- **Taper.** `taper` grows a ring's radius along the pith, so rings are cones and a flat-sawn face bunches into one cathedral.
- **Knots.**
  - A knot turns the trunk's rings round it over a reach of several of its own sizes (`knot_flow`, replacing the fixed `knotFlow`), so the rings swirl into an eye.
  - A knot takes a `check`, a dark split along the grain through its heart.
  - A knot's `rise` becomes an angle whose stretch is predictable: 1 over the sine of the angle between the knot's way and the face.

**[B10] Veins group and break.**
- A vein's strength varies along it by noise, down to gaps (`breaks`).
- The veins of a spacing gather into bands (`bands`, with a band's width and its cloud), with clear stone between.

The field, the way and the seed do not move with `real`, as before.

**[B11] The weave is drawn as threads, not as cells.**
- **The twill** is a smooth diagonal at its written angle, each float a round thread lit by the bump, never stepped a whole thread a row.
- **The weft** shows where it floats, as flecks scattered by the seed, its share of the face set by the weave and not by a stripe.
- **The rib** is its own feature, three to four threads wide, averaged under [B08] at its own scale, so it outlives the thread.
- **The period round** a closed surface is fitted to a whole count of threads, so the ball has no seam.

**[B12] A swatch stage is a command, not a look.**
- `liven swatch <material>` draws a flat swatch of the material at a known size in millimeters under a fixed studio light. That light is the stage's own: a sized light, a surround of panels and a light gray ground.
- It draws the swatch at the dial stops asked, and, given a picture, sets that picture beside the swatch at the same scale.
- The picture is read from wherever it is given, such as a spike's ignored `reference/`, and is never copied into the tree.

The rounds are then judged against their photographs.

**[B13] Every new key is a key of the material's table, or of the light, by today's rules.**
- A material's new keys are found through `like` key by key and dialed by `real`.
- A mesh's own `pattern` table may override them.
- `liven materials` lists them with the rest.

The real end still may not move the field: no new key that places a feature (`taper`, a knot's place, `bands`' layout) moves with `real`. Keys that weigh a feature (`breaks`, a check's darkness, the weft's fleck share) do.

**[B14] The arc may open now, on its own worktree, beside `cage-chart`.** Per [F10], the two share no files. Whichever joins second rebases over the other.

---

## Open Questions {#open-questions}

- **Whether bounce reads the floor's color from the light alone or from the thing's floor.** A thing's `floor` names its plane, which is exact. A use with no floor needs the light's own `ground` color. Settle this by reading `Scene.contact` when the step is walked; it does not change what gets drawn.
- **The tone curve's exact shape.** It could be an ACES-like fit or a single-parameter shoulder. Settle it on the swatch stage by eye. It is opt-in, so no posted look depends on it.

---

## Non-goals {#non-goals}

- **Subsurface, light through stone and skin.** It needs a back depth the light's picture does not keep. It is its own brief, reopened from brief A's non-goal, for stone and skin together.
- **Eased edges on a slab.** A slab's square edge is a known gap of the extrusion, not of the material. Out of this arc.
- **Cloth's own construction: seams, topstitching, selvedge, creases.** It is geometry and art on a garment, not a pattern of the material.
- **End grain shown.** That is a member the spike draws, not engine work; the engine already draws it.
- **Global illumination, ray-traced reflections, image-based lighting and image textures.** The light stays analytic and every pattern stays computed. [B04] and [B05] are their stand-ins.
- **Settling any material's tables.** That is round 4 of the spike, after this arc joins.

---

## Exit {#exit}

**An arc**, one, on this brief. Its steps, in order:

1. **A light's size** ([B03]), with the shade's softness following it.
2. **Bounce** ([B04]).
3. **The surround of panels** ([B05]), read by `reflection` and the coat.
4. **The tone curve** ([B06]).
5. **Materials in millimeters** ([B07]).
6. **Averaging over the footprint** ([B08]), shader and `PatternField` alike.
7. **The rings' pores, taper and knots** ([B09]).
8. **Veins that group and break** ([B10]).
9. **The weave as threads** ([B11]).
10. **`liven swatch`** ([B12]).

Each step is held by its own fixtures and tests. Each new key is checked against `./check-looks` with the key absent ([B02]). Then round 4 of `spikes/material-patterns/` is drawn on it, at `real` 0, 0.3 and 1, on the swatch stage and on round 3's shapes.

<!-- tug-brief: 68f64007 -->
# A scene's light

**Purpose:** Neomod's light is settled and written down, and a movie has no way to state one. Every scene of the lighting spike drew its light by hand: the panel's shadow turned off shape by shape, each shade a second shape in a hex picked by eye, each far tone mixed by hand. A movie or a shot states its light once, and the things in it read it.

---

## Purpose {#purpose}

The `lighting` spike (`spikes/lighting/`, closed 2026-12-05 after three rounds) answered yes to its question: the plan of `briefs/liven-lighting-plan-brief.md` reads as one light across a panel, a scene, a figure in depth, a room and two faces. The rules are in `docs/neomod.md`, "Light". What the spike could not do is in its notes' Faked tables, 21 rows, and that brief's [B14] and [O08] say the engine's needs are briefed from them.

The user's words that bind this brief, from the spike's reviews:

- "We're not going for super realism" (a chest in shade when a figure faces away from the light).
- "gimme the third tone".
- "I kinda like how quirky and semi-real this turned out. Let's go with only the planes" (a lamp).
- "It is good enough … kinda quirky, and in a good way" (the contact shadow, one leaning ellipse).
- "Make this a knob we can tune" (the shine).

This is the first of two briefs from the Faked tables. The second, `briefs/liven-face-swoop-brief.md`, is a face's swoop and shine, and reads this one's light.

---

## Evidence {#evidence}

**[F01] A movie cannot state a light.** There is no table for one. In the spike the direction is numbers written into the mannequin's block (`LOFF = [-0.16, -0.08]`, `CAST = [0.2, 0.1]`, the 0.8 and 0.3 of `rl`) and into each movie's hand-drawn shapes. **(verified: `spikes/lighting/props/mannequin.toml` and the five movies, written in this session)**

**[F02] The style's shadow has three numbers and one switch.** `[shadow]` reads only `dy`, `blur` and `alpha` (`Sources/LivenKit/Style.swift`, lines 520 to 524). A shape turns it off with `shadow = false`, true by default (`Sources/LivenKit/Scene.swift`, line 1357, and `shapeKeys`, line 390); a group, a use and a movie cannot. **(verified by reading, 2026-12-05)**

**[F03] So a scene says `shadow = false` everywhere, and a built-in member cannot be used in one as it is.** `props/plant-scene.toml` is the built-in `potted-plant` copied with its five `shadow = true` turned to `false` and nothing else changed. Every shape of every scene says `shadow = false`. **(verified: the spike's files)**

**[F04] A formula can mix two colors and cannot shade one.** `mix(a, b, f)` takes two colors, a role or hex each, and gives hex (`Sources/LivenKit/Bingo.swift`, line 1873, through `Scope.style`, line 693). Nothing lightens, darkens or reads a color's lightness. A shade is a role, `<role>-shade`, which a formula cannot reach from a param's color. Every deeper tone in the spike is a hex picked by eye: the floor's, the far limb's, the lit top of a maroon sideboard. **(verified by reading; the lighting brief's [F10] found the same)**

**[F05] A two-tone limb is two shapes, and a lit block is a clipped rect.** Each bar of the mannequin is drawn whole in its shade and again narrower (0.64 of its width) in its lit tone, moved toward the light: 70 limb shapes where 20 would do. A block's lit face is a rect clipped to the block and ended at the block's corner by a formula (`xr`). **(verified: `mannequin.toml`)**

**[F06] A far limb's tone was a mix by depth, and its third tone two more params.** `far_lit = "#b3ab93"` and `far_shade = "#857e69"` on `cream` (`#f7ecd7`) with `cream-shade` (`#bdb59d`). Which limb is far, the member's own formulas already know: it is the depth they sort by. **(verified: `mannequin.toml`; the tones are the ones the user approved in round 3)**

**[F07] A cast shade is a copy of the caster for every receiver.** Each arm bar is copied in the shade tone, moved away from the light, once for each block it may fall on and clipped to it: 20 shapes. The nose's on the head the same way. **(verified: `mannequin.toml`)**

**[F08] The engine already combines and clips outlines.** A `path` built by `op` takes other shapes' outlines in each frame (`PathShape.combine`), and `clip` cuts a shape to another's outline. Neither can move an operand before it is used. **(from `CLAUDE.md`'s account of `Shapes/Path.swift`; not re-read for this brief)**

**[F09] A contact shadow is an ellipse written beside each thing.** In a hex picked for that floor; on the mannequin a `floor_shade` param the movie must give. It leans to the side away from the light by a number typed in. **(verified: `prop.liven`, `room.liven`, `mannequin.toml`)**

**[F10] Tone by distance is seven hand-mixed params a figure, and a built-in member cannot be pulled at all.** `distance.liven` gives the middle and far mannequins `skin`, `side`, `far_lit`, `far_shade`, `joint`, `joint_shade` and `floor_shade`, each mixed by hand toward `#b9dfea` by 0.3 and 0.55. A member whose colors are roles has no param to pull. **(verified: `distance.liven`)**

**[F11] Light on a plane and a lamp's light are hand-drawn polygons.** In `room.liven` the back wall's lit part, the dim walls and the patch on the floor are polygons in picked tones; the lamp's light is two discs clipped to the wall and a patch on the sideboard, shown with the lamp by a `frame.opacity`. **(verified: `room.liven`)**

**[F12] A hard shadow is the cheap one, and no shadow is cheaper.** Core Graphics draws whatever casts a shadow alone, one at a time (`ShadowGate`); the GPU painter's plan paints a hard shadow with one operation and has a `dx` already. A scene with the panel's shadow off casts none. **(the lighting brief's [F12], read by an agent there; that it is cheaper is inference, not measured)**

**[F13] Four engine briefs already give part of what the figure needs.** `briefs/liven-frame-once-brief.md`: a `let` worked out once for a use for a frame. `briefs/liven-draw-order-in-time-brief.md`: `frame.z`, so a far limb is one shape behind the body. `briefs/liven-outlines-by-formula-brief.md`: `frame.from`, `frame.to` and `frame.width` on a `limb`, a path through points, and a point in three dimensions with rotation and projection. `briefs/liven-params-in-time-brief.md`: a param a use moves in time. **(verified: each brief's decisions read 2026-12-05)**

---

## Decisions {#decisions}

**[B01] A movie states its light in a `[light]` table, and a shot in `[shot.<name>.light]`.** Its keys: `sky`, a color; `from`, the direction the light comes from; `amount`; and `shine` ([B10]). A shot's table stands over the movie's for that shot. A movie with a `[light]` is a scene, and one without is a panel and draws exactly as it does today: nothing in this brief changes a movie that states no light. `from` defaults to the manner's upper left and `amount` to the two tones as the palette gives them, so `[light]` with a `sky` alone is already a scene ([B04], [B05] of the lighting brief).

**[B02] The light is readable in a formula.** Bingo gets readers for the scene's light: its direction, its amount, its sky and its shine. A member's formulas place a shade strip, a crescent, a cast shade and a contact shadow from them, in place of `LOFF`, `CAST` and the numbers of [F01]. On a panel the readers give the manner's fixed light, so one member's formulas serve a panel and a scene. A direction that does not change is kept under `briefs/liven-frame-once-brief.md`, not worked out for each shape.

**[B03] Stating a light turns the style's shadow off for everything in the scene.** Every shape, a cast member's own `shadow = true` included, and a label. This is [F03]: the built-in plant stands in a room unedited. Nothing turns it back on for one shape; a scene that wants a shadow draws one, as a contact shadow ([B08]).

**[B04] A formula works out a color's shade.** A Bingo function gives the shade of a color, a role or hex, as `mix` gives a blend ([F04]): for a role the palette names a `-shade` for, exactly that role's shade, so two red things stay the same red in shade; for any other color, a tone worked out to sit where the palette's shades sit. It takes a depth, so one function gives the second tone and the third ([B06]). With it a body painted through a param, a floor and a skin each have a deeper tone to name.

**[B05] A `limb` draws two tones, and a formula says whether a face is lit.** A `limb` takes a second paint for its shade and the share of its width that is lit, with the hard edge on the side the light puts it: one shape where the spike drew two ([F05]). For a block, the engine does not learn what a solid is: a reader says whether a direction in the member's own space faces the light, and the member's formulas pick each face's tone with it. This rests on the point in three dimensions of `briefs/liven-outlines-by-formula-brief.md` ([B04] there) and on its `frame.from`, `frame.to` and `frame.width` ([B01], [B02] there), which this brief does not ask for again.

**[B06] The third tone is the shade function at a greater depth, and the member says which limb is far.** A far limb's lit side sits a little under the body's shade and its shade side one tone deeper, as [F06]'s four hex show on `cream`; the function of [B04] is fitted to give them. "Behind the body from the light" is the depth the member already works out to order its limbs under `briefs/liven-draw-order-in-time-brief.md`, so the engine adds no test of its own.

**[B07] A cast shade is one written thing: a caster, a receiver and nothing else.** A shape that names the part in front and the part behind is drawn as the caster's outline, moved away from the light by a reach, cut to the receiver's outline and painted in the receiver's shade. It follows both outlines in each frame, as `op` and `clip` do ([F08]). The mannequin's 20 copies become one shape for each pair that can fall on each other.

**[B08] A thing on a floor gets its contact shadow from the scene.** A use, a group or a shape names the floor it stands on, and the engine draws one ellipse at its foot, as wide as the thing, in the shade of the floor's own color ([B04]), leaning to the side away from the light. One ellipse and no more, which is what was approved. The thing says nothing about color or direction.

**[B09] A use or a group states how far off it is, and every color in it is pulled toward the scene's sky.** One number. The pull mixes each color the thing paints with, roles and hex alike, its shades, its third tone and its contact shadow among them, toward `sky` and takes its saturation down. It is applied where a color is resolved, so a built-in member whose colors are roles is pulled like any other ([F10]). Facing is untouched by it: the two causes of tone stay apart, as the manner's rule says.

**[B10] The shine's strength is one amount in the light.** `shine` in `[light]`, 0 to the role's own `-shine`, readable in a formula and given by a use where one head wants its own. It is stated here because it is the light's; what reads it on a hat and on hair is the second brief's.

**[B11] A plane states how it faces, and a lamp has a place.** A shape that is a wall, a floor or a top says which way it faces and takes the lit or the dimmer tone of its color from the light, in place of [F11]'s picked tones. A lamp is stated in the scene with a place, a color, a reach and a count of steps, and a plane that names it is tinted toward its color in that many flat steps with hard edges, shown while the lamp is lit. A lamp tones planes only: nothing else can name one, which is the rule the user chose.

**[B12] Everything is hard-edged and flat.** No blur, no soft edge and no gradient is added by any decision here. This is the look, and it is what both painters draw cheaply ([F12]); the GPU painter's plan is told that a scene casts no style shadow and that a cast shade and a contact shadow are ordinary filled outlines.

**[B13] The checks.** `just test` green and `./check-looks` passing with no reference moved, since no written movie states a light. New tests: a scene against the same movie with `shadow = false` written on every shape, frame for frame; the shade of each palette role against its named `-shade`; a two-tone limb against the two shapes it replaces; a cast shade against the hand-clipped copy; a contact shadow and a pulled use against hand-mixed values; a shot's light over a movie's; one worker against many.

**[B14] The measure is the spike's movies with the fakes taken out.** Before the arc is judged done, `prop.liven`, `turnaround.liven`, `distance.liven` and `room.liven` and the mannequin are copied to scratch and rebuilt on these keys, and must look as round 3's sheets do. The counts are reported against today's: 70 limb shapes and 20 cast copies in the mannequin, seven hand-mixed params a far figure, and `plant-scene.toml` gone.

---

## Open Questions {#open-questions}

- **How a scene is told from a panel beyond stating a light.** Carried from the lighting brief's [O07]. [B01] makes `[light]` the whole test. Whether a shot kind, a set or a camera also implies one waits on the method notes' sub-project 1.
- **Whether a figure's light may differ from its scene's.** Also carried from [O07]. [B10] lets a use give its own `shine`; a use that gives its own direction is cheap to allow and easy to misuse, and the user has not said.
- **What a direction is.** The spike's light is from the upper left and well toward the viewer. A figure in depth needs all three parts of it to say which face of a block is lit; a flat prop needs only the side. Whether `from` is written as an angle with a lean toward the viewer, as a point in three dimensions, or as a word with numbers behind it is for the first step to settle, with [B04] of the outlines brief in hand.
- **How a shade is worked out for a color the palette does not name.** The palette's 17 shades were picked by eye and are not one rule. The function must return them exactly for their roles; what it does between them, and for a skin, wants a small table drawn and looked at.
- **Where a thing's foot is.** [B08] needs the point a thing stands on. A plant's foot line is stated by the manner; a figure's is its feet, which move. Whether it is the bottom of the thing's box or a point the member names is not settled.
- **A beam cut by what it crosses.** The Faked table asks for a beam from an opening, cut by what stands in it. [B11] tones a plane and leaves the patch of daylight on a floor a drawn shape. Nothing the user approved needs the cut yet.
- **What Tooled's cast does in a scene.** The lighting brief's [B12] left it undecided. [B03] turns off a shadow Tooled does not have; the rest reads roles Tooled may not name.

---

## Non-goals {#non-goals}

- **Realism.** No rendering, no bounce, no penumbra, no depth buffer. The engine does not know depth; a formula says it.
- **Blur, glow and soft edges.** Refused on the sheet: "Neither is good."
- **A lamp that tones a figure, a face or a thing standing by.** Ruled out by the user in round 1.
- **A long shadow thrown across a floor.** One ellipse was approved.
- **A solid as a kind of shape.** [B05] gives a reader and leaves the solid to the member.
- **A style's `[shadow]` with a direction or a color.** The panel's shadow stays straight down and black; a scene does not use it.
- **Redrawing the built-in cast or moving a look.** A movie with no `[light]` is unchanged.
- **Faster formulas, draw order, outlines by formula and params in time.** Each has its brief ([F13]).
- **A face's shade.** `briefs/liven-face-swoop-brief.md`.
- **A camera, a set's floor and depth as places.** The method notes' sub-project 1. [B09]'s one number is all this brief takes from it.

---

## Exit {#exit}

**An arc,** opened after `briefs/liven-frame-once-brief.md`, `briefs/liven-draw-order-in-time-brief.md` and `briefs/liven-outlines-by-formula-brief.md` have landed, since [B02], [B05] and [B06] stand on them. `briefs/liven-params-in-time-brief.md` is not needed first.

The order the work wants: the `[light]` table with its readers and the shadow off ([B01] to [B03]), which alone lets a built-in member stand in a scene; the shade function ([B04], [B06]), after the table of the open question has been looked at; the two-tone limb and the facing reader ([B05]); the cast shade and the contact shadow ([B07], [B08]); the pull by distance ([B09]); the plane and the lamp ([B11]). It lands with its tests ([B13]), `docs/liven.md`'s account of a movie's light, the two gaps of `docs/neomod.md`'s "Known gaps in the engine" that it closes taken out, with the style folder's copy kept equal, and `CLAUDE.md`'s layout. Its last step is the measure of [B14].

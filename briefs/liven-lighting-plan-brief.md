<!-- tug-brief: 331f275e -->
# A lighting plan for Liven

**Purpose:** Light in Liven has been settled a piece at a time, in a manner document, a method note, eleven rounds of two spikes and one brief, and the pieces now contradict each other. This brief gathers them and proposes one plan: what a light is, what reads it, what casts a shadow, and what stays as it is, to be drawn on one sheet and judged before any of it is built.

---

## Purpose {#purpose}

The user, on 2026-12-05, after the depth mannequin's first round carried its depth in three tones: "We need a lighting brief that harks back all the way to `notes/liven-method.md` and proposes a comprehensive lighting plan that matches up with all the progress that has come in over the past day or so."

The words it has to honor, in the order they were said:

- "Neomod is jaunty, never dusk and gloom" (the method notes, settled point 3).
- "No dusk and gloom" and a scene needing "a light of its own" (the target frames spike, round 1).
- "the shading on the face doesn't work" (`briefs/liven-neomod-language-brief.md`), which became "No shade on a face".
- "Lincoln looks like he's wearing a headband. Heh. We need better lighting effects" (after round 9).
- "We just need to be subtle about the effects, eh? This is art, not science."
- "A kind of *clever flatness* or *just enough 3D*" (of figures in depth on flat sets).

The decisions below are a proposal for the user to approve, change or strike. Nothing here is built until the sheet of [B13] has been looked at.

---

## Evidence {#evidence}

**[F01] Neomod has a light already, and it is fixed.** A body has two tones, "a round thing has its shaded side on the lower right", and one shine, "a pair of diagonal bands at the upper left" (`docs/neomod.md`, "Drawing a thing", rules 4 and 5). The shade is "cut paper, never a gradient". Every body role has a `<role>-shade` and a `<role>-shine`. So the manner already implies a light from the upper left, and never says so. **(verified by an agent's reading, lines 26, 27 and 80 to 102)**

**[F02] The style's shadow is not a shadow on a floor.** "one hard shadow, straight down 6 px at 240 with no blur, at alpha 0.28", and "The hard shadow is the enamel standing off the panel, not a shadow thrown on the ground below" (`docs/neomod.md`, lines 108 and 176). The engine reads only `dy`, `blur` and `alpha` from a style's `[shadow]` (`Sources/LivenKit/Style.swift`, lines 520 to 525): no direction and no color. A shape turns it off with `shadow = false`; a group cannot (`Scene.swift`, lines 1357 and 392). **(verified by an agent's reading)**

**[F03] Scenes left the style's shadow behind, by hand.** Settled point 8 of `notes/liven-method.md`: "Scenes do not use the style's hard shadow". Round 2 of the target frames spike drew "No style shadow in any scene", and the notes record what fought: "a scene says `shadow = false` nearly everywhere". A room "wants a floor shadow thrown from its light". **(verified by an agent's reading: method line 33; spike notes lines 86, 189 and 984)**

**[F04] A scene has its own sky and light, and depth is told by tone.** Settled points 1, 3, 4 and 9: "depth told by tone, by repetition and by overlap"; "A scene has its own sky and light. Far planes go toward the scene's sky, never toward the style's teal ground"; the background "substantially desaturated, as aerial perspective"; scene colors "to become roles, likely a base color with a pull toward the sky". Round 2: "an interior may be dim at its edges but its subject stands in clear warm light, never in gloom." **(verified by an agent's reading: method lines 26 to 34; spike notes line 123)**

**[F05] The scenes faked every light they have.** The spike's Faked table asks for: "A light with a place, which lights planes in their own perspective and picks each body's shade side"; "`[shadow]` with a direction, a scale that follows its group, and a way to turn it off for a whole group or movie"; "A light that tones a plane by how it faces"; "A beam from an opening, cut by what it crosses"; "A shade thrown by a part onto the part behind it, from the scene's light"; "A scene's own sky or backdrop, apart from the style's ground". A lamp's light on a wall was a 520 px halo, and a fire's light on the floor read "as a rug". **(verified by an agent's reading: spike notes lines 61, 95 and 925 to 962)**

**[F06] On a figure, one light did what nothing else did.** Round 2: "A shade side picked by the light, not carried round by the limb". Round 3: shade as "one plane down the trunk's right side, one under the chin, and the shadow each arm throws on the shirt", and "its shade belongs to the whole figure … one light did what thicker limbs alone would not have." **(verified by an agent's reading: spike notes lines 203, 258 and 289)**

**[F07] Shade on a face failed once and is wanted again, differently.** Round 5 found "A modeled nose and lips and grey shade planes on the face" among the causes of homely faces, and ruled "no shade on the skin"; `docs/neomod.md` says "No shade on a face" and "A face stays one flat tone". Round 8 drew a lean face's hollow as "a thin wash of the deeper tone, so it darkens what it lies on and is never paler", which was accepted. After round 9 the stovepipe read as a headband because its brim throws no shade, and the notes restate the rule as "no shade that is not the light's". `docs/neomod.md` has not been changed. **(verified by an agent's reading: spike notes lines 452, 482, 797, 908 to 912; neomod lines 26 and 279)**

**[F08] The individual's brief gives a figure a light.** `briefs/liven-individual-up-close-brief.md`: [B04] "A figure has a light: one direction and one amount"; [B05] "The light is subtle, and its amount is low by default"; [B06] "A face gets planes for the light to read, worked out from the skull's landmarks". Its open question: one fixed direction, "upper left as an enamel's shine would have it", or "a param of the use so a scene can light its people from its own window or lamp". **(verified by an agent's reading of the file as it stands)**

**[F09] The mannequin's tones are by depth, not by a light.** Its notes: "Three tones and no line: `cream` for what is lit (the front plates, a near limb), `cream-shade` for a side and for a limb level with the body, `steel` for a far limb. So light means front and near". The tone is a formula of a part's depth toward the viewer. It reads well at three quarters, and "The back view is one tone". Every part says `shadow = false`, and its contact shadow is a black disc at 0.4 that is "faint on the dark floor". **(verified by an agent's reading, and I looked at the sheets)**

**[F10] A formula cannot shade a color.** Bingo has `mix(a, b, f)` and nothing that lightens, darkens or reads a color's lightness. A shade is a role, `<role>-shade`, which a formula cannot derive from a param's color: "A shade cannot be worked out from a param's color" (the spike's notes), and round 8 asked for "A color's lightness, readable in a formula." **(verified by an agent's reading: `Bingo.swift` line 1873; spike notes lines 836 and 993)**

**[F11] Lamps are a different thing from lighting, under one word.** In `docs/neomod.md` "light" means a lamp, a bulb or a tube: "Light is the manner's one effect", "at most one lit part", "A light reads only against something darker than it", "Light is sparing". Its known gaps: "No glow. Nothing blurs", "A halo is a color written out", "gradients are for a lamp and its halo only". None of that is about which side of a body is in shade. **(verified by an agent's reading, lines 11 to 13, 114 to 121, 271 and 302 to 304)**

**[F12] On the GPU a hard shadow is nearly free and a soft one is not.** The GPU painter's plan paints an item directly for "a hard shadow (blur 0) with one operation" and through a layer for a soft one; soft shadows go through a separable Gaussian in atlas passes; its `PaintShadow` already has a `dx`. Today Core Graphics draws whatever casts a shadow alone, one at a time across threads (`ShadowGate`), and what that costs has not been measured. **(read by an agent in `.tug/arcs/gpu-painter/plan.md`; that hard is "nearly free" is its inference)**

**[F13] Tooled has its own convention and no shadow.** Its light edge is the outline drawn first in `edge`, offset down and to the right, and it has "No gradients, glows, drop shadows, blurs or highlights" (`docs/tooled.md`). **(verified by an agent's reading)**

**[F14] The contradictions, stated plainly.** (a) One hard shadow straight down ([F02]) against scenes that do not use it ([F03]). (b) A fixed shade side ([F01]) against a light a scene can place ([F05], [F08]). (c) "No shade on a face" against a brim's shade on a forehead ([F07]). (d) Shade as cut paper ([F01]) against a soft wash ([F07], [F08]). (e) Tone by depth ([F09]) against tone by facing a light ([F06], [F08]). (f) "gradients are for a lamp and its halo only" against a lamp that lights a wall ([F05]).

---

## Decisions {#decisions}

**[B01] Two words, kept apart: a lamp and the light.** A *lamp* is a thing that glows: a bulb, a tube, a flame, a screen. Every rule of `docs/neomod.md` about it stands as written ([F11]). *The light* is what falls on things: it decides which tone a surface takes and where a shadow lies. This brief is about the light. The manner document gets both words and stops using one for both.

**[B02] Tone has two causes, and they are never mixed up.** *Facing*: a surface turned to the light takes its role's own color, and one turned away takes its `-shade`. *Distance*: a thing farther off is pulled toward the scene's sky and loses saturation ([F04]). A figure's far arm is in shade because the body is between it and the light, which is facing; a figure far down the floor is paler and grayer, which is distance. This settles [F14](e): the mannequin's `steel` far limb becomes shade, and its tones come from the light.

**[B03] On a panel, nothing changes.** A cast member drawn alone, an icon, a sign, an overture, the whole built-in cast: the light is the manner's own, from the upper left, shade on the lower right, the shine at the upper left, and the style's hard shadow straight down as "the enamel standing off the panel". This is [F01] and [F02] named as one fixed light. No built-in member is redrawn and no look moves.

**[B04] A scene states its light, once.** A movie or a shot that is a scene says so with a light of its own: a sky, a direction and an amount. Stating one turns the style's panel shadow off for everything in it, which ends "`shadow = false` nearly everywhere" ([F03]) and settles [F14](a): the panel shadow belongs to panels. The direction defaults to the manner's upper left, so a thing carried from a panel into a scene keeps its shade side unless the scene says otherwise, which settles [F14](b).

**[B05] A scene is never gloomy, by rule and by default.** Its sky is its own and never the style's teal ground; its subject "stands in clear warm light"; edges may be dim. The default amount of light is the manner's two tones as they are today, no darker.

**[B06] A body reads the light in two tones with a hard edge.** Shade stays "cut paper, never a gradient" on every material but skin: enamel, metal and matte cloth. Which side is in shade is picked by the light and not carried round as a limb turns ([F06]). A figure in depth picks the tone of each solid by how it faces: this is what gives the mannequin's back view two tones.

**[B07] Skin takes the light's shade as a thin wash, and nothing else.** The rule in `docs/neomod.md` becomes: no shade on skin that is not the light's. The light's shade on skin is a wash of the skin's own deeper tone, never gray and never paler, at a low amount by default ("subtle", [F08]); a person may ask for more, as an older lean face does. It lies where a face's form is: the sockets, the nose's side, under the cheekbone, under the lower lip, under the jaw, from the skull's own measures. This settles [F14](c) and (d): hard on enamel, a wash on skin. Whether the wash has a hard or a soft edge is settled on the sheet.

**[B08] Three shadows, each with its own name and rule.**
- *The panel shadow*: the style's, straight down, hard. On a panel only ([B03]).
- *A contact shadow*: where a thing meets a floor, a flat shape under it in the floor's own deeper tone, never black, drawn toward the side away from the light. In a scene, every thing that stands on a floor has one.
- *A cast shade*: one part's shade on the part behind it, from the light: a brim on a forehead, a nose on a lip, an arm on a shirt, a sleeve on a wrist. It is the outline of the part in front, moved away from the light and clipped to the part behind. This is what makes a hat a hat.

**[B09] A lamp in a scene may light what is near it.** A lamp with a place tints the surfaces near it toward its color, with a hard or stepped edge, and may be the scene's light or a second one. A scene has at most two lights that shade: its own and one lamp, as round 2 found ("the fire and a shaft of daylight"). A beam through an opening is a shape of the light's color cut by what it crosses. This settles [F14](f): a gradient remains a lamp's and its halo's; a wall lit by a lamp is a flat tint, not a gradient.

**[B10] Hard before soft.** Shade, shadows and beams are hard-edged shapes in flat tones, which is the look and is also what the GPU paints cheaply ([F12]). Blur and glow are not part of this plan; the wash on skin is the one place softness is even asked about ([B07]).

**[B11] Fine light sheds by size.** A cast shade, a face's planes and a contact shadow drop out below a drawn height, as the manner's sizes table already does for the cast shadow ("none" at 48 px). The two tones stay at every size.

**[B12] Tooled is untouched.** Its light edge and its rule of no shadow stand ([F13]). A scene's light is read by Neomod's bodies; what Tooled does in a scene is not decided here.

**[B13] The plan is drawn on one sheet before any of it is built.** A spike, `lighting`, whose question is whether this plan reads as one light across Neomod. Its sheet: a prop on a panel beside the same prop in a scene; the depth mannequin's turnaround lit from the upper left, with its contact shadow; one approved face at four amounts of light, with a hat's brim; a room with a window as its light and a lamp as a second; a figure near and the same figure far. It fakes whatever the engine cannot do and lists each fake, as every spike does.

**[B14] What the engine needs is briefed after the sheet, from its Faked list.** Expected, from [F02], [F05] and [F10]: a movie's or a shot's light (a sky, a direction, an amount, a lamp with a place); the light readable in a formula; a color's shade worked out in a formula; a shadow that a group or a scene turns off and that has a direction and a color; and a cast shade as one shape's outline on another. None is decided here: the sheet says which are worth building and in what form.

**[B15] This brief governs light wherever another document differs.** [B04] and [B05] of `briefs/liven-individual-up-close-brief.md` are replaced by [B04], [B06], [B07] and [B08] here; that brief's planes of the face ([B06] there), its two new measures and its hat that clips stand, and read this light. `docs/neomod.md` is changed when the spike graduates, not before.

---

## Outcome {#outcome}

The sheet of [B13] was drawn and judged in three rounds on 2026-12-05 (`spikes/lighting/`, closed; its `notes.md` has each round and the user's words). The plan reads as one light. What each decision became:

**[O01] Stand as written:** [B01], [B03], [B04], [B05], [B06], [B10], [B11], [B12]. A prop on a panel and in a scene is the same drawing; only its shadow changes. On a body, every solid is lit with its shade on the side away from the light: a strip on a limb, the edge at the corner on a block, a crescent on a head. A chest goes into shade when the figure faces away from the light, and that is accepted: "We're not going for super realism".

**[O02] [B02] changes: a figure in depth has three tones.** A far limb, behind the body, has its lit side a little under the body's shade and its own shade side one tone deeper. "gimme the third tone". Distance still pulls every tone toward the sky, the third among them.

**[O03] [B07] is replaced: the light's shade on skin is a swoop, not a wash.** A wash at an amount, hard or soft, was refused: "It doesn't look like lighting. It looks like a bug." What was approved is **one bold cut-paper shape with an angle to it**, in the skin's one deeper tone, hard-edged and never two deep: a wedge under whatever stands over the forehead, a brim or a hairline, thin on the light's side and deep on the other, carried round and down the side of the face away from the light to a point at the jaw. That is **the swoop, and it is the default**: "plain `swoop` is the right amount of lighting quirkiness I want for this style". Nothing soft. No shade in the sockets, under the cheekbone or under the lip. The nose's shade, a clean triangle, and the split, the face's whole far side in shade, were drawn and are **dropped from the style**: on the second face they were "too much", and the user ruled them out on 2026-12-05. A face has the swoop and nothing stronger.

**[O04] New: the shine answers the light, and its strength is one knob.** The manner's two diagonal bands on a hat's upper left, as hair already wears them, tie a head to the light. "Just a little quieter. Make this a knob we can tune."

**[O05] [B08] settled:** the contact shadow is one ellipse in the floor's own deeper tone, leaning away from the light. "It is good enough … kinda quirky, and in a good way." The cast shade stands: an arm's on a trunk, a nose's on a mannequin's face, a brim's as the head of the swoop.

**[O06] [B09] settled: a lamp tones planes only,** in flat steps with hard edges, and never a figure. "I kinda like how quirky and semi-real this turned out. Let's go with only the planes."

**[O07] The open questions below are answered** as: a third tone, yes ([O02]); the wash's edge, neither ([O03]); how far a contact shadow leans, as drawn ([O05]); what a lamp does to a face, nothing ([O06]). Two stay open: how a scene is told from a panel beyond stating a light, and whether a figure's light may differ from its scene's.

**[O08] What follows:** a "Light" chapter of `docs/neomod.md` from this section; and the engine briefs of [B14], from the Faked list of `spikes/lighting/notes.md`. The swoop and the shine, and no other shade on a face, are to be worked out from the skull's landmarks, the hat's fit line and the hairline, which the individual's rig has, and not typed for each head as the spike typed them.

---

## Open Questions {#open-questions}

- **A third tone.** The mannequin's far limb in `steel` read well, and the method notes list "a third tone" among things to try. [B02] says a far limb is in shade; whether a body gets a deeper shade for what is both turned away and behind is for the sheet.
- **The wash's edge on skin ([B07]).** Hard, like every other shade in the manner, or soft. Soft costs more on the GPU and may be the difference between subtle and a patch.
- **How a scene is told from a panel ([B04]).** A movie that states a light is a scene, which is simple. Whether a shot kind, a set or a camera also implies one is not settled, and sub-project 1 of the method notes ("a camera with a place", "A group has a depth") will want to say.
- **How far a contact shadow leans.** Straight under the thing, or thrown away from the light by an amount the light states.
- **Whether a figure's light may differ from its scene's.** The individual's brief asked. [B04] gives a default; a use that overrides it is cheap to allow and easy to misuse.
- **What a lamp does to a face.** A face lit warm by a fire is exactly the kind of effect that turned homely in round 4.

---

## Non-goals {#non-goals}

- **Realism.** No rendering, no bounce light, no ambient occlusion, no soft penumbra. Two tones, flat shapes, "art, not science".
- **Blur and glow.** `docs/neomod.md` lists "No glow. Nothing blurs" as a gap in the engine. It stays a gap; a lamp's halo is as it is.
- **Redrawing the built-in cast or moving a look.** [B03].
- **A camera, a set's floor and depth.** Sub-project 1 of the method notes. The light is designed so they can read it, and no more.
- **Engine code.** [B14] names what is expected; the briefs for it are written from the spike.
- **Tooled's and `tug`'s looks.** [B12].

---

## Exit {#exit}

**A design spike, `spikes/lighting/`,** with the question and the sheet of [B13]. It can start at once: it needs none of the four engine briefs, and it fakes what it must. It graduates into three things: a "Light" chapter of `docs/neomod.md` that states [B01] to [B11] as the manner's rules and removes the contradictions of [F14]; the tones and shadows of the depth mannequin's round 2 and of the individual; and one or more engine briefs from its Faked list ([B14]).

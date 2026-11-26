# People and animals in Default and Neomod, and a `dude` in every style

**Purpose:** The people and animals of the built-in cast are poor in Default, and a Neomod scene draws Default's because Neomod has none of its own. They are to be redrawn in both styles, to the standard of Tooled's, and the one good figure there is, Neomod's person, becomes a member of every style called `dude`.

Its sibling is `briefs/liven-neomod-cast-brief.md`, landed as `7a09812`, which rigged Neomod's cast, drew its missing things and renamed `person` to `dude`. This brief stands on `briefs/liven-prop-rig-brief.md` and `briefs/liven-rigged-cast-brief.md`, both landed. Its study landed as `c1eeb95`; this is the brief revised with what the user approved from it on 2026-11-25.

---

## Purpose {#purpose}

The user, after the cast arc landed: "The people and animals in neomod and default are *terrible*. We have such a *nice* person shape in the neomod examples. Let's redo the people and animals in these two styles. The ones in tooled are great. No need to change them, but we could take some inspiration from them in how good they are."

On the sketch's four questions:

- On Neomod's rule of no drawn face: "dumb rule. reverse it."
- On a skin tone for Default's people: "need to tread carefully on skin tones, eh? Can we maybe find a gray level that works?"
- On the scope, the four people and four animals: "you have it right."
- On Neomod's `person`: "add a person to the other styles, but rename this cast member one to `dude`".

On the study's sheets:

- "Neomod's people are white. They need to be gray. The gray I want is *STEEL*. Use steel for neomod and default."
- "For tooled skin color, make the people's face color match the default/more-yellowish color that Apple uses for emoji when no skin tone is used."
- "The cat's legs need to be attached to the body."
- "Use the full face for the dude in neomod", of face B, eyes, lids, brows and mouth.

And then, of skin: "Maybe we offer an option in all the style for `skin tone` and offer the yellow or gray in all three styles."

---

## Evidence {#evidence}

**[F01] The pictures shown as bad are Default's drawings.** The user's two pictures, a figure of pills with a round dark head and a flamingo of pills, stand on Neomod's slate ground. Neomod's `props/` had no `kid` and no `flamingo`, so a Neomod scene draws the fallback chain's, which is Default's first (`StyleCast`). **(verified by listing `Sources/LivenKit/Styles/neomod/props/` and `default/props/`)**

**[F02] Default's figures are drawn as its manner says.** `docs/default.md`, "Rigging": a person or an animal has two small rounds for eyes "in `paper` on a `graphite` head", "its limbs are pills", brows and a mouth are "short pills in `graphite`", and "a person carries one signal color, its clothes'". The rule yields the mannequin; the drawings are not a slip from it. **(verified)**

**[F03] Default never had a people sheet or an animals sheet** before this study. Its manner was settled on eight things, seven of them objects (`spikes/drawing-manner/default/notes.md`). Tooled's text has the sections "People, animals and plants", "An animal's face" and "Building a face" (`docs/tooled.md`). **(verified)**

**[F04] Default's figures are about half the drawing Tooled's are.** By lines of prop file, Default against Tooled: `kid` 223 and 437, `neighbor` 223 and 421, `baker` 232 and 429, `uncle` 234 and 440, `dog` 226 and 311, `cat` 151 and 279, `rooster` 234 and 323, `flamingo` 204 and 293. **(verified by `wc -l`)**

**[F05] Neomod's good figure is cut clothing, not pills.** Neomod's `dude`, first `person`: a maroon jacket cut wide at the shoulder, a cream shirt's V and a black tie, navy slacks, shoes, hands, a neck, hair in one swept piece, skin in one tone (`skin`, `#d99a6c`), a lit badge and one hard shadow (`docs/neomod.md`, "Two figures"). **(verified)**

**[F06] Neomod's manner forbids a face.** `docs/neomod.md` says "no drawn face" of a person in "Two figures" and again in its list of what the manner does not do. **(verified)**

**[F07] The rig's contract gives every person eyes.** `Tests/LivenKitTests/CastRigTests.swift` holds a person's parts as `head`, `eyes`, both arms, forearms, hands and legs, with the gestures `blink`, `nod`, `wave` and `walk` and the poses `wave` and `hips`. **(verified)**

**[F08] What makes Tooled's figures good is written down.** `docs/tooled.md`: "a person stands with attitude"; "people differ by hair, clothes and stance, not by face"; "an animal is a silhouette in profile", one paint for the body and one small accent, with a face that is "emotionless, never missing"; a head turned to us where the profile leaves no room for a face. **(verified)**

**[F09] The study is drawn and its notes give each manner's section as a draft.** `spikes/drawing-manner/figures/`: for each of Default and Neomod a people sheet, an animals sheet, sizes and motion, with Default's `gray.liven` and Neomod's `face.liven`, their props, and `notes.md`, whose "Default: the rules as drawn" and "Neomod: the rules as drawn" are the draft text. Every prop there passes `liven check` and carries its kind's contract, and the motion sheets show no part tearing or leaving its joint. **(verified from `notes.md`; the pictures were looked at by the user)**

**[F10] `steel` is `#9ca5b1` and loads in any look.** It is Default's middle neutral, the fourth of the seven grays on `default/gray.liven`, and Default's roles are laid under every style (`Style.borrowed`), so a Neomod prop may name it. **(verified in `Sources/LivenKit/Styles/default/style.toml` and `notes.md`)**

**[F11] The study drew Neomod's people in `skin`, and said why.** Its notes: "the enamel palette has no neutral that sits as a face on the slate ground." The user has overruled the tone; how `steel` sits on that ground has not been drawn.

**[F12] In Default the gap parts a cat's foreleg from its body.** On `default/animals.liven` both cats' forelegs stand as a separate piece with ground showing between leg and body, as the manner's even gap parts any two pieces. **(verified from the user's picture)**

**[F13] Tooled's people have skin of bare hide.** In `Sources/LivenKit/Styles/tooled/props/`, `kid`, `neighbor`, `baker` and `uncle` paint the face, hands and bare legs `hide` (`#d39a55`), with tube limbs whose `core` is `hide`. Rule 3 of `docs/tooled.md` says a thing is never all paint and at least one part stays bare. **(verified by `grep`)**

**[F14] Tooled already has a yellow close to the emoji's.** `sun` is `#ffd23c`, and it is the kid's cowlick ("a sun cowlick") and the disc of the `face` member. Apple's emoji with no skin tone is a yellow drawn as a gradient, not one flat value; no value was sampled from it for this brief.

---

## Decisions {#decisions}

**[B01] The four people and four animals are redrawn in Default and drawn in Neomod.** `neighbor`, `baker`, `uncle`, `kid`, `dog`, `cat`, `rooster` and `flamingo`. The user confirmed the eight. Default's `robot` and `face` stay as they are.

**[B02] Tooled's eight keep their drawings; its four people change their skin's paint and nothing else.** They are the standard the other two are held to ([F08]). The one change is [B05], the user's on seeing the study.

**[B03] Every style offers two skin tones, gray and yellow, and no other.** The gray is `steel`, `#9ca5b1`, which the user chose from `default/gray.liven` ([F10]); the yellow is that of an emoji with no skin tone. No person in any style has a flesh color. The user first gave gray to Default and Neomod and yellow to Tooled, then proposed: "Maybe we offer an option in all the style for `skin tone` and offer the yellow or gray in all three styles."

**[B04] Each style's palette carries three skin roles.** `skin-gray` and `skin-yellow` are the two tones, each style's own value of them, tuned to its ground; `skin` is the style's default, equal to one of the two. Default's and Neomod's `skin` is the gray, Tooled's the yellow, as the user first set them. Neomod's present `skin = "#d99a6c"` is replaced, so no drawing can reach the warm tone. The three roles join those laid under every style (`Style.borrowed`), so a person loads in any look.

**[B05] Every person takes its skin through a `skin` param.** `kid`, `neighbor`, `baker`, `uncle` and `dude` in all three styles carry `skin = "skin"` in `[params]` and paint the face, the neck, the hands and any bare limb `$skin`, as a member takes its `paint` today. A use chooses with `with = { skin = "skin-yellow" }` or `"skin-gray"`; a scene changes all its people at once by setting the `skin` role in its `[style]` overrides. The param is part of the name contract, the same in each style. In Tooled this replaces `hide` on skin ([F13]), and the yellow is a role of its own and not `sun`, so the kid's cowlick still reads against its face ([F14]).

**[B06] Every Neomod person wears the full face.** Face B of `neomod/face.liven`: two eyes under lids, brows with one raised, and a mouth turned up at one end, the same on every person, `dude` included. The rule of [F06] is reversed in the open: `docs/neomod.md` and its `manner.md` lose "no drawn face" in both places, and any test that holds the plain face is changed with that said.

**[B07] A cat's legs are joined to its body.** No ground shows between a foreleg and the body it belongs to ([F12]): the leg overlaps the body at its joint and reads as one animal. The same holds for every animal's limbs in both styles; the gap parts an animal's head, its accent and its far limbs from its body where the study has it so, and never a near limb from the body it grows from.

**[B08] Neomod's `person` is `dude`, and every style has a `dude`.** The rename is landed. Default and Tooled each gain a `dude` drawn in their own manner, the same figure: the console operator in a jacket, shirt, tie and slacks ([F05]).

**[B09] `dude` joins the contract, which becomes 22 names in three styles.** It carries a person's parts ([F07]) and the poses and gestures the other people carry, the same in all three. Tooled's cast gains a member; its 21 change only as [B05] says.

**[B10] A figure is cut shapes of what it wears and what it is, never pills.** The study's draft sections ([F09]) are the rules, as corrected by [B03], [B06] and [B07]. The pill rule of [F02] is struck from `docs/default.md`.

**[B11] People differ by clothes, hair and stance.** The four people and `dude` share one head and one face in each style, as Tooled's do ([F08]), and a person stands with some attitude.

**[B12] Every figure is drawn ready to rig**, as the study's are ([F09]): each part of the contract its own group with its joint where it turns, limbs overlapping at a round joint, brows, lids and a mouth single paths.

**[B13] Each manner's text gains its section on people and animals.** `docs/default.md` and `docs/neomod.md` and their carried copies take the study's draft sections, corrected as [B10] says, so the assistant draws a new figure the same way.

**[B14] The study's props are the starting drawings.** Each shipped member begins from its prop in `spikes/drawing-manner/figures/<style>/props/`, not from a blank file, and is changed where this brief differs from it: Neomod's skin, the cat's legs.

**[B15] No posted Short's frame moves.** `./check-frames` prints `1149 frames, 0 differ`.

---

## Calls you have not seen {#unseen-calls}

- The cat's head is turned to us in both styles, as the study's notes suggest and as Tooled's is; the profile cat is dropped. Say so to ship the profile.
- The rule of joined legs is carried to every animal, not the cat alone ([B07]).
- The option is a `skin` param on each person plus a `skin` role a scene may override ([B04], [B05]); the alternative is a scene-wide setting alone, with no choice per person.
- Each style keeps the default you first gave it: gray in Default and Neomod, yellow in Tooled ([B04]). Say so to give all three one default.
- The app gets no new control: the param shows in the inspector as any prop's param does. A Skin Tone pop-up is not in this work.
- Tooled's yellow is its own role and not `sun` ([B05]); to use `sun` itself, say so, and the kid's cowlick changes color.
- Skin covers hands and bare legs as well as the face, since a painted face over hide hands reads as a mask ([B05]).
- Bare `hide` is no longer a skin a Tooled person can have; say so if it should stay as a third tone in Tooled alone.
- The study's sheets are left as drawn, with Neomod's warm skin and the cat's parted leg; the shipped members are what is corrected.
- Tooled's `dude` and the Tooled skin change are made in the Default arc, each shown to you alone before it lands.

---

## Open Questions {#open-questions}

- **Whether the gray holds as a face on Neomod's slate ground and on Tooled's hide** ([F11]). `steel` was chosen on Default's light ground. Each style's `skin-gray` may be its own value ([B04]); what is open is how far from `#9ca5b1` it may move before it stops being the gray the user picked. Each arc draws its five people in both tones and shows them before the animals.
- **The yellow's value in each style** ([B04], [F14]). The emoji's face is a gradient, so one flat value has to be chosen beside it, and it must hold on a light ground, a slate one and a dark hide one. Each arc tries two or three on the kid and the user picks.
- **Whether a Tooled person is still partly bare.** With skin painted, a person may be all paint, against rule 3 ([F13]). Either a garment stays bare `hide`, as some already are, or the rule gains an exception for skin. Reading the four people settles which each needs.

---

## Non-goals {#non-goals}

- **Redrawing Tooled's people and animals.** Only the skin's paint changes ([B02]).
- **Default's `robot` and `face`, and every object member** ([B01]).
- **A flesh color in any style.** Gray and emoji yellow are the two tones, in all three ([B03]).
- **A skin-tone control in the app.** The param is edited as any prop's is ([B05]).
- **Two eyes alone as Neomod's face.** Tried as face A and rejected ([B06]).
- **New poses or gestures.** The figures are redrawn under the contract there is.

---

## Exit {#exit}

**Two arcs, in turn**, since both edit `CastRigTests`, `docs/liven.md` and `CLAUDE.md`:

- **Default, with Tooled's part:** the eight redrawn and `dude` drawn in `Sources/LivenKit/Styles/default/props/` from the study's props ([B14]), skin through the `skin` param with the three skin roles in Default's palette ([B04], [B05]), the cat's legs joined, each rigged to its contract and drawn alone at its three forms; `docs/default.md` and `manner.md` rewritten per [B10] and [B13]; Tooled's three skin roles, its four people taking the `skin` param and its `dude` drawn ([B04], [B05], [B08]), with `docs/tooled.md` and its `manner.md`; the contract's count raised to 22 ([B09]).
- **Neomod:** the eight drawn in `Sources/LivenKit/Styles/neomod/props/` from the study's props, rigged, with skin through the `skin` param; `dude` given face B, its rig as a person and the param; Neomod's three skin roles in place of its warm `skin` ([B04]); `docs/neomod.md` and `manner.md` with the face rule reversed and the section added ([B06], [B13]).

Each ends with `./check-frames` printing `1149 frames, 0 differ`.

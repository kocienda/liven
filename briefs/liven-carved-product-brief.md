# Carved in the product: the styles, the day and night switch, and the first built-in cast

**Purpose:** Liven's own graphics come out Apple-shaped because the product has no drawing manner, no cast of its own, and advice that points at SF Symbols. This brief puts Carved into the product: two built-in styles that are easy to switch between, the manner told to the assistant, and sixteen built-in cast members.

---

## Purpose {#purpose}

The user's direction, items 1 and 2:

- "The manner written into the product: Carved as a style Liven ships (day and night), with whatever the style needs to say about drawing, a `drawing` instruction for the assistant beside naming, casting and lettering, and the reference's 'try `symbol` or `picture`' advice reversed so SF Symbols come last."
- "A built-in cast: everyday objects, people, animals and tech things as props in the Carved manner, shipped as text the way the built-in moves and behaviors are, usable as they stand and as the examples the model imitates."

And, on accepting the recommendations: "I definitely want to make it easy to change between the light/dark morning/night variants of the carved style. Please make it easy for me to do that in the app."

This is the third of five briefs. It depends on `liven-carved-sizes-brief.md` (the rules and the sizes) and `liven-carved-engine-brief.md` (the keys the cast is written with).

---

## Evidence {#evidence}

**[F01] The built-in looks are `tug` and `liven`, defined in `Sources/LivenKit/Style.swift`.** `tug` is the struct's defaults; `liven` is a dictionary laid over them (lines 131-140). `Style.builtIn` lists both (126). **(verified, read from the code)**

**[F02] A style's palette takes any names.** Every key of `[palette]` is read as a color (65-66), and `color = "<name>"` resolves any of them. A name the style lacks throws "no color `x` in the palette of style …" (95-101). So a Carved prop used in a `liven` scene fails to load today. **(verified)**

**[F03] The app offers `liven` as the one built-in style and `tug` only to a scene already in it.** `Styling.builtIn(current:)` (`Sources/LivenAppCore/Styling.swift:131-133`). New writes `[style] name = "liven"` (`CanvasSizes.swift:51-60`, default at 98-100). Choosing a style writes `style.name`. **(verified)**

**[F04] The spike's two styles differ only in the ground and `letter`.** `carved/styles/hide.toml` is a plain hide ground; `night.toml` is `liven`'s dark dotted ground with cream letters. The drawings do not change between them. **(verified)**

**[F05] There is no built-in prop.** `Props.expand` (`Sources/LivenKit/Prop.swift:159-186`) reads `<name>.toml` in one folder beside the scene and throws on a miss. Moves and behaviors fall back to texts in `BuiltInMoves.swift` and `BuiltInBehaviors.swift` after the scene's and the library's folders. The Cast panel, Insert ▸ Prop, the cast list sent with a prompt and the `@` completion list This Scene and Shared only. **(verified)**

**[F06] The advice to reach for a symbol is one sentence.** `docs/liven.md:1987-1990`: "A mark the list lacks is a new type … Before that, try `symbol` or `picture`." It reaches the assistant because `Reference.writing` embeds `docs/liven.md` from "The three layers" to "The app" in the prompt. `ClaudeCode.swift` itself never mentions symbols. **(verified)**

**[F07] The assistant's instructions are named blocks joined in order.** `naming`, `casting`, `lettering`, `scripting`, `behaving` and the rest (`Sources/LivenAppCore/ClaudeCode.swift:181-324`), and the API connection assembles the same ones (`AnthropicAPI.swift:170-200`). There is no block about drawing. **(verified)**

**[F08] The spike holds drawings of nearly every member proposed.** Document, folder, clock and lock in `carved/sheet.liven`; neighbor, baker, uncle, kid, rooster, dog, cat and flamingo as props in `carved/tries/props/`; laptop, code window, robot and chip in `carved/tries/tech.liven`. All are written with the faked edge and stacked strokes. **(verified)**

---

## Decisions {#decisions}

**[B01] Carved ships as two built-in styles, `carved` and `carved-night`.** They sit beside `liven` in `Style.swift`. A preset was rejected because a preset can be absent and the built-in cast cannot depend on something absent. Each carries the manner's numbers in its `[drawing]` table and sets IBM Plex Serif Bold.

**[B02] `liven` stays what New writes.** Whether New writes `carved` is a later choice, made once the cast exists and has been used.

**[B03] A style names its twin, and the app switches between twins in one gesture.** `carved` and `carved-night` name each other; a style file may name a twin too, so a user's own day and night pair gets the same switch. In the app:

- The Style pane shows a Day and Night control at its head whenever the scene's style has a twin.
- The same switch is a menu item with a key equivalent, and a toolbar item.
- A switch writes `style.name`, as one undo step, and keeps the scene's `[style]` overrides.

**[B04] A built-in member falls back to the Carved palette.** Where a scene's style lacks a color a built-in member names, the member takes it from Carved, so it loads and looks right in a `liven` or `tug` scene. A style that does define the name wins. This answers [F02].

**[B05] Built-in props are shipped as text and found last.** They are prop files as text in the engine, as the built-in moves are. A prop is looked for beside the scene, then among the built-ins; the scene's own of the same name wins. The Cast panel, Insert ▸ Prop, the cast list and the `@` completion gain a Built In section.

**[B06] The first cast is sixteen members, four of each kind.**

- Objects: document, folder, clock, lock.
- People: neighbor, baker, uncle, kid.
- Animals: rooster, dog, cat, flamingo.
- Tech: laptop, code window, robot, chip.

Each is rewritten from [F08] with the engine brief's keys, so each is short enough to be an example a model imitates.

**[B07] The full form of all sixteen is drawn and approved first.** Per the sizes brief's [B01], large is the manner's first register. The small and mark forms of each follow, after the user has seen the full forms on both grounds.

**[B08] A member holds its name and a scene chooses whether to draw it.** The prop carries the word; a use asks for it. It is set in capitals, tracked wide, in `letter`, and is never drawn below 96 px.

**[B09] The assistant gets a `drawing` instruction.** It sits beside `naming`, `casting` and `lettering` in both connections. It is short: draw in the scene's manner; in Carved, follow the manner's rules; use a built-in or cast member before drawing anew; imitate the built-in members' text; check every face by eye at the size it is used. The manner's drawing rules from `docs/carved.md` are sent with the reference, as `Reference.writing` is.

**[B10] The reference's advice is reversed.** A thing the kinds lack is drawn from `path`, `rect`, `disc` and the new kinds, or taken from the cast. A `picture` is for a photograph or supplied art. A `symbol` comes last, for interface glyphs a scene quotes on purpose.

**[B11] The spike's starter and its styles are not carried over as files.** The styles become [B01]; the starter's templates are written out in each built-in member, since a prop stands alone. After this lands, nothing the product needs is in the spike.

---

## Calls you have not seen {#unseen-calls}

- The styles are named `carved` and `carved-night`, not the spike's `hide` and `night`; change the names in [B01].
- The switch is offered in three places (the Style pane, a menu item with a key, the toolbar); say which to drop if that is too many. The key equivalent is not chosen here.
- A style file may name a twin ([B03]), which extends the switch past the two built-ins.
- The built-in cast appears as a third Cast section, "Built In", beside This Scene and Shared ([B05]).
- The sun, the sunflower, the gear, the message, the rocket, the portraits and the four abstractions (algorithm, build, tools, process) are left out of the first sixteen ([B06]).
- A use asks for the name with a key on the use ([B08]); its spelling is left to the arc.

---

## Open Questions {#open-questions}

- Whether Carved's palette fallback ([B04]) applies only to built-in members or to any prop. Only built-ins is decided; a user's own Carved prop taken into a `liven` scene would still fail on a missing color, and the user may want that to work too.

---

## Non-goals {#non-goals}

- **Making `carved` the default for New.** Deferred by [B02].
- **Carved as a preset.** Rejected in [B01].
- **Retiring the spike.** It stays as reference; [B11] only ends the product's need for it.
- **New Prop and the prop document's assistant.** They are `liven-cast-making-brief.md`.
- **Wobble.** It is `liven-wobble-brief.md`; the styles' `[drawing]` table leaves room for its value.
- **Changing the `liven` or `tug` look.** The Shorts' frames must not move.

---

## Exit {#exit}

An arc. A likely order:

- The two styles, the twin, and the switch in the app.
- Built-in prop lookup, the palette fallback, and the Built In section wherever the cast is listed.
- The sixteen full forms, drawn in groups of four, each sheet shown to the user on both grounds before the next. Every face is checked by eye at the size it is used.
- The small and mark forms.
- The `drawing` instruction, the manner sent with the reference, and the reversed advice in `docs/liven.md`.
- `swift test` and `./check-frames`, which must print `1149 frames, 0 differ`.

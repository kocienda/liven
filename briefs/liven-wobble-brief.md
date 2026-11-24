# Wobble: a hand's redrawing, in motion only

**Purpose:** In the Carved manner an outline is true at rest and is redrawn by a hand while the thing moves. The engine cannot do this, and the spike faked it with lists of path morphs. This brief decides wobble as a value of the style.

---

## Purpose {#purpose}

The manner's rule 6: "Wobble belongs to motion. While a thing moves, even in a small wiggle, its outline may be redrawn a few times a second, a hand redrawing it, and it is true again when it comes to rest."

The user's direction, item 4, lists "`wobble` as a style value that comes in only with motion" among what the engine must gain.

This is the fifth of five briefs. It lands last because it changes no prop's text: the cast drawn in `liven-carved-product-brief.md` gains wobble without being rewritten.

---

## Evidence {#evidence}

**[F01] The manner has already decided what wobble is.** One value of the style, the outline's displacement in pixels, 3 as drawn; zero at rest, rising with how fast the thing is moving, turning or scaling; stepped, redrawn about eight times a second and held between; applied to every outline, `rect`, `disc` and `text` included. Continuous noise "reads as jelly". (`spikes/drawing-manner/carved/manner.md`, "Wobble".) **(verified; the user agreed to this in the spike)**

**[F02] The spike fakes it with `d` morphs.** `carved/wobble.liven` and the rooster's body in `tries/props/rooster.toml` each list five `move` acts between hand-written variants of one outline. Only a `path` can be morphed, so a `rect`, a `disc` and a `text` cannot wobble at all today. **(verified)**

**[F03] The engine already has what a deterministic wobble needs.** Bingo's `rand` and `noise` share one hash; `ago` reads a thing's pose at an earlier moment; a move's `d` morphs through `PathData.paired` and `blend`. **(read from the project's layout notes and `docs/liven.md`; the fit to wobble is inference until tried)**

**[F04] Frames are drawn on several threads, in any order.** So a frame's wobble cannot depend on the frame drawn before it. **(the project's layout notes, `ExtentTests`)**

**[F05] The posted Shorts must not move.** `./check-frames` must print `1149 frames, 0 differ`. **(the project's rule)**

---

## Decisions {#decisions}

**[B01] Wobble is one value of the style.** It lives in the `[drawing]` table of the engine brief's [B02], in pixels. `carved` and `carved-night` set 3. `liven` and `tug` have none, so no existing scene changes and [F05] holds.

**[B02] It is zero at rest and rises with motion.** A thing's wobble is worked out from how fast its place, tilt and scale are changing at that moment, whatever moves it: an act, a named move, a `frame` formula, a clock or a simulation. It reaches the style's value at a brisk motion and never passes it. A thing that has stopped is true again.

**[B03] It is stepped.** The outline is redrawn about eight times a second and held between, per [F01].

**[B04] It applies to every outline.** `path`, `rect`, `disc`, `text` and the new kinds of the engine brief, with their light edge and their core moving with them. A `picture` and a `symbol` do not wobble.

**[B05] One hand per thing.** The parts of a prop use or a group share a step, so a thing is redrawn as a whole, and each outline is displaced differently so it does not read as a shake.

**[B06] It is the same on every render.** A frame's wobble is a function of the thing, its outline and the step, never of the frame before, per [F04]. Drawing a scene twice gives the same frames.

**[B07] A thing may opt out.** A shape, a group or a prop use may set its wobble to zero. Lettering that must stay readable while it moves is the case.

**[B08] The faked morphs are removed.** The built-in rooster and anything else carried from [F02] lose their morph lists once this lands.

---

## Calls you have not seen {#unseen-calls}

- A thing opts out with a key on the shape, group or use ([B07]); the manner said nothing about opting out.
- A `picture` and a `symbol` never wobble ([B04]).
- The parts of one thing share a step ([B05]); the other choice is each outline on its own clock, which is busier.
- Wobble is driven by any cause of motion, a simulation included ([B02]); say so if a simulated thing should stay true.

---

## Open Questions {#open-questions}

- How much motion gives how much wobble: the speed at which it reaches the style's value, and how quickly it falls to zero when a thing lands. It has to be settled by eye on a movie, since [F01] says only "rises with how fast".
- Whether a thing that is only fading or being drawn on (`appear`, `draw`) counts as moving. The manner names moving, turning and scaling.
- How an outline is displaced: by moving its anchors and control points, or by resampling it. The first is what the spike's morphs did and keeps corners; it is the starting point.

---

## Non-goals {#non-goals}

- **Wobble at rest.** The manner forbids a bent outline in a still.
- **Continuous noise.** Rejected in [F01].
- **A wobble written per shape as path variants.** That is the fake this replaces.
- **Any change to `liven` or `tug` scenes.** Ruled out by [F05].

---

## Exit {#exit}

An arc, with movies for the user's eye.

- The value in the style and the displacement of one `path`, stepped and deterministic.
- Motion read from a thing's pose, then every outlined kind, the edge and the core.
- The opt-out.
- A demo scene of the built-in cast in motion (a fly, a wiggle, a spin, a landing), rendered on both grounds and shown to the user to settle the open questions.
- The faked morphs removed, `swift test`, and `./check-frames` at `1149 frames, 0 differ`.

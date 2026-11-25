# `neomod`: a third built-in style, mid-century modern

**Purpose:** Liven carries two styles, `tooled` and `default`. The user wants a third, called `neomod`, a riff on retro mid-20th-century modern, arrived at by a spike from a mood board.

This is inserted ahead of `briefs/liven-prop-rig-brief.md` and `briefs/liven-rigged-cast-brief.md`, beside `briefs/liven-tooled-one-look-brief.md`: the styles are refined before the rig and the cast are built on them.

**Landed, 2026-11-25.** `neomod` ships as the third built-in style: `docs/neomod.md` is its manner, `Sources/LivenKit/Styles/neomod/` carries its one look, the manner, a starter and a cast of nine, and `Examples/neomod.liven` shows it. The folder is found, loaded and offered with no code naming it, as [F02] expected; only doc comments and the tests' lists of looks changed. The open questions below were settled by the calls the arc was opened on, each written under its question.

---

## Purpose {#purpose}

The user asked: "I want to run a spike to add a *third* built-in style that I want to call *neomod* which is a riff on a retro-mid-20th-century-modern style. I have reference images I can supply as a *mood board* when we get down to this point."

---

## Evidence {#evidence}

**[F01] A style is a folder of assets.** `Sources/LivenKit/Styles/<name>/` holds `style.toml`, optionally `style-night.toml`, `manner.md`, `manner.toml`, `starter.toml` and `props/`; `tooled/` has all of them and `default/` only `style.toml`. **(verified)**

**[F02] A carried style is found by its folder.** `Style.builtIn` is described in `Sources/LivenKit/Style.swift` as each style folder in the engine's bundle, `default` first. So a `neomod/` folder there should be loaded and offered with no code naming it. Read from the comment, not run with a third folder; the app's `Styling.builtIn` names Tooled's looks in its own comment and may list them by hand.

**[F03] A style with no cast still draws the cast.** A use is found in `props/` beside the scene, then Shared, then the scene's style folder's `props/`, then the fallback chain `default`, `tooled` (`StyleCast`). **(verified in `briefs/liven-style-folders-brief.md` as landed)**

**[F04] A manner's own color roles load only in its own looks.** Only the fallback cast's roles are laid under every style, so a prop drawn in roles of its own fails elsewhere. The `default` spike met this (`spikes/drawing-manner/default/notes.md`, "Gaps in the engine"). **(verified there)**

**[F05] What a manner can draw with today.** Flat paint and gradients, a line with widths by size, the light edge, the tube `core`, a shadow, wobble, forms by size and `shed_below` (`briefs/liven-style-folders-brief.md`, [F06]). Whether the engine can overprint one color on another, misregister a paint from its line, or lay a grain, which mid-century print often does, was not checked.

**[F06] Two manners were settled by drawing, the same way.** Tooled from sheets under `spikes/drawing-manner/carved/`, `default` from `spikes/drawing-manner/default/`: eight things at 240 px, a size study, the grounds and a motion study, with notes of draft rules and engine gaps. Earlier studies sit beside them (`block`, `gouged`, `line`, `lit`, `overprint`, `pop`, `symbols`, `tiles`); none was read for this brief. **(verified that they exist)**

**[F07] There is no mood board yet.** The user will supply reference images when the spike starts. Nothing about the look, its colors, its line or its ground can be decided before then.

---

## Decisions {#decisions}

**[B01] The style is called `neomod`.** The user's name.

**[B02] It is a riff, never a copy.** As Tooled is "a mood, never a copy" of tooled leather, `neomod` takes the period's register from the mood board and no designer's or studio's own drawings, characters or marks.

**[B03] The spike waits on the mood board and starts from it.** The first act is reading the board and writing down what it shows: shapes, palette, line or no line, texture, type, how people and things are simplified ([F07]). The draft rules come from that list, not from a general idea of the period.

**[B04] It is settled by drawing.** The same sheets as the two before it ([F06]): eight things at 240 px, a size study at 96, 48 and 24 px, its ground or grounds, and a motion study, each approved by the user before any rule is written as the manner's text.

**[B05] It is complete as Tooled is complete.** Rules, a palette, a ground, a `[drawing]` table, three forms, a label rule, a value for wobble, a manner text, a starter, and a list of what it does not do, shipped as a style folder with no code ([F01]).

**[B06] It draws with what the engine has.** A rule the board asks for that the engine cannot draw is listed as a gap in the spike's notes and not worked round ([F05]), as `default`'s spike did.

**[B07] Its things are drawn to be rigged.** Each part that would move is its own shape or group with its pivot where it turns, per `briefs/liven-prop-rig-brief.md`, [B04], so the manner is not settled on drawings that cannot move.

**[B08] `neomod` is not offered until it has a small cast of its own.** Reversed on 2026-11-25 at the user's word, after the first spike's sheet beside the fallback cast (`out/neomod-beside.png`) showed the fallback members jarring badly at 96 px and up: tan leather, brown outlines and drawn faces on slate enamel. The first spike drew no cast; before the look is offered in the app, a small `neomod` cast is drawn, the things a scene most often names and the figures of [B12], in `Sources/LivenKit/Styles/neomod/props/`. Members it has not drawn still come from the fallback chain ([F03]). This supersedes the third-style non-goal of `briefs/liven-rigged-cast-brief.md` for `neomod`.

**[B09] A ground is one flat color, never a gradient.** The user's rule, given on 2026-11-25 on seeing the first dusk ground ("*PLEASE* no gradients in the background"). It holds for the look's one ground.

**[B10] The first spike drew in the treatment "panel and sign", on one ground.** The treatment is now [B11]'s. Of the three tries (`spikes/drawing-manner/neomod/notes.md`, "The three tries"), the hardware of the panels in a sign's shapes with one part lit is the one the sheets are drawn in, the other two left on the tries sheet for the user to point at. `neomod` is one look, the panel ground: a dusk ground was drawn beside it as a `twin` and dropped on 2026-11-25 at the user's word ("We *do not* need a dusk version of the neomod style. Only one variant per style is required. Drop dusk.").

**[B11] The treatment sits between panel and "panel and sign", leaning toward the sign, about 60/40.** The user's answer on 2026-11-25, on reviewing the first spike's tries: of the three, neither A (panel hardware alone) nor C (that hardware in a sign's shapes, one part lit) as drawn, but a blend weighted 60 to C and 40 to A. So C's ingredients stay, the tilted body cut as a sign's board, one lit part to a thing, the row of bulbs, the tube; but they are spent more sparingly and A's quiet carries more of each thing: a plate and its hardware, screwed down, read first, and the sign's shape and light come second. This replaces [B10]'s treatment; its one ground stands.

**[B12] The person is drawn twice: a plain figure and a robot.** The user's answer on 2026-11-25. The first spike's person was a robot (a cream helmet, lamp eyes, a coverall); it stays as a member of its own, and a human figure in the manner is drawn beside it, with no drawn face beyond what the manner allows and one lit part, such as a badge.

**[B13] Three of the first spike's drawings change in the next round.** The user's picks on 2026-11-25:
- **The gear's lamp.** A red lamp in a black ring reads as a famous film's computer, against [B02]; the hub is redrawn so it does not.
- **Fewer starbursts.** The chat's goes; one at most on a sheet of eight, where it is part of the thing's shape rather than added beside it.
- **The folder and the document.** The two most generic of the eight: each gets a bolder tilt and more of a sign's silhouette, or more of a panel's hardware, per [B11].

**[B14] Nothing is drawn for its own sake.** The user's word on 2026-11-25, on seeing the second round ("*cut down* on the extraneous elements"), with four examples: the clock needs no row of lights, and its corner's starburst is lit in their place; the lock's glow is scaled down; the gear's separate green light goes, and its center glows green; the chat loses the dots at its upper corners. Read with [B11], the panel's share of a thing is a bezel or a clip where a lamp needs one, never screws, rivets or a row of bulbs added as texture, and a halo stays close to its lamp.

---

## Calls you have not seen {#unseen-calls}

- The spike's folder is `spikes/drawing-manner/neomod/`, and its eight things are the eight of the Tiles and `default` sheets (document, folder, chat, clock, lock, gear, person, rocket), so the three manners read against each other; name others if wanted.
- The mood board's images are kept out of the repository, described in the spike's notes instead, since they are other people's work; say if they should be kept in the spike's folder.
- `neomod` starts as one look, as Tooled is becoming; no night or dusk twin is drawn: one variant per style is the user's rule.
- The manner's text will be `docs/neomod.md`, beside `docs/tooled.md`.

---

## Open Questions {#open-questions}

- **Whether the period's print effects are within the engine's reach** ([F05]). Overprinted color, paint off its line and paper grain are much of the look in many references. If the board leans on them, the spike either finds them in gradients and offset shapes or lists them as engine work, and the user decides whether `neomod` waits for that.
  - *Settled: it did not arise.* The treatment the user chose ([B11]) is enamel hardware, solid parts with one hard shadow and a lit lamp, drawn with what the engine has; no sheet leaned on overprint, misregistration or grain, and the manner's "Known gaps in the engine" lists only what the drawings met.
- **How its roles load in other looks** ([F04]). The same gap `default` has. It is one decision for both styles, roles laid under every style or a prop that names its look, and belongs to the arc that fills in `default`'s folder; `neomod` takes whatever that settles.
  - *Settled for now: `neomod` is not in the fallback chain.* `StyleCast.fallbacks` stays `default`, `tooled`, so neomod's roles load only in its own look and its members draw only in a `neomod` scene; a `neomod` member opened in another look fails on its roles, which `docs/neomod.md` lists as a gap. A scene in `neomod` draws Tooled's members for every name its own cast lacks, since Tooled's roles stand under every palette.
- **Which members the small cast holds** ([B08]). At least the eight of the sheets and the two figures of [B12]; which of the fallback cast's members beyond them a `neomod` scene is likely to name is settled when that arc opens.
  - *Settled: the spike's nine.* document, folder, chat, clock, lock, gear, person, robot and rocket, each copied from `spikes/drawing-manner/neomod/props/` as the second round left it, with its full form at 240 and its small and mark forms; nothing was redrawn, and no member of the fallback cast beyond them was added.

---

## Non-goals {#non-goals}

- **A full `neomod` cast.** Only the small cast of [B08]; the rest come from the fallback chain.
- **Engine drawing features.** Gaps are listed, not built ([B06]).
- **Changing `tooled` or `default`.**

---

## Exit {#exit}

**Done.** The arc this exit names has landed (see the note under the title). As written before it:

**A design spike.** `spikes/drawing-manner/neomod/`, begun when the user supplies the mood board: the reading of the board, the sheets of [B04] and their looks, and notes of the draft rules and the engine's gaps, shown and changed until approved. The first spike was reviewed on 2026-11-25 ([B11], [B12], [B13]). Next is a second drawing round in the same folder, redrawing the sheets in [B11]'s treatment with [B13]'s changes and [B12]'s two figures, for approval. Then an arc writes `docs/neomod.md` and `Sources/LivenKit/Styles/neomod/` in the layout of [F01] with the small cast of [B08] in its `props/`, confirms the folder is found and offered as [F02] expects, and prints `1149 frames, 0 differ` from `./check-frames`.

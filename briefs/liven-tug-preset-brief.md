<!-- brief-skeleton v1 -->

# Tug as a preset, and `pile` edited by its times

**Purpose:** Liven still wears the Tug Shorts it was born in: three shapes, a built-in look and a coded choreography that only make sense for Tug are offered to every scene as if they were Liven's own. The user wants them gathered into a preset that can be loaded, and wants a proposal for what `pile`, the one coded choreography, becomes.

---

## Purpose {#purpose}

Two open questions were carried through every brief since `briefs/overture-app-brief.md`: whether the Tug-specific shapes and the built-in `tug` look stay in a published app, and what `pile` becomes. On 2026-11-21 the user answered the first:

> I think that the Tug-specific resources and look should become a *preset* we can load into Liven

and asked of the second, "Give me a proposal!" The proposal made in reply was approved as written, with the observation that `pile`'s nudge is "A bingo use case! However, we defer that for now." The preset proposal was approved the same way.

This is the last of four briefs from that review. It lands after `liven-score-brief.md`, whose rebuilt ruler `pile`'s markers go on, and after `liven-settings-toolbar-brief.md`, whose General pane gains its Presets row here.

---

## Evidence {#evidence}

**[F01] Three shape kinds are Tug's by their own description.** `ShapeKinds.all` (`Sources/LivenKit/Shapes/Shape.swift:64–77`) lists twelve kinds. `pill` is "a capsule with an optional glyph (session, commit)", `mark` is "Tug's session dot in one state", `wave` is "Tug's thinking wave: three bars on the real wave's loop". The others (`page`, `crop`, `window`, `laptop`, `rect`, `disc`, `symbol`, `text`, `picture`) describe nothing Tug's own; `crop` and the `tuck` act serve any scene that cuts to a real picture. **(verified)**

**[F02] The built-in look is `tug`, and it is what a scene naming no style gets.** `Style`'s defaults are `name = "tug"`, a palette of role names (`blue`, `blue-dark`, `amber`, `amber-dark`, `green`, `red`, `gray`, `white`, `ink`, `orange`, `yellow`, `teal`, `violet`, `pink`) and the face `IBMPlexSans-Bold` (`Sources/LivenKit/Style.swift:31–40`). `loadDrawing(prop:)` and a scene with no `[style] name` take `"tug"` (`PropDrawing.swift:57,111`). `liven` with no `--styles` looks in `styles/overture` under the current directory (`Sources/liven/main.swift:17,105`). **(verified)**

**[F03] `pile` is code, and its file is only times.** `Pile` (`Sources/LivenKit/Pile.swift`, 246 lines) draws six windows that fly in from the edges, each later landing nudging the ones under it with a decaying push; a squeeze before the snap; four windows straightening into the cells `slots.0`–`slots.3` with their numerals; the rest thrown clear. Its scene file takes `choreography`, `size`, `fps`, `style`, `cells`, `lands` (six times), `snap`, `until` and `fade`, and it needs the cells `slots.0`–`slots.3` and `tray`. A window's flight is a constant 0.42 s before its land. **(verified)**

**[F04] `pile`'s frames are inside the frame gate.** `short-layout`'s overture is a posted Short drawn by `./check-frames`, which must print `1149 frames, 0 differ` (`CLAUDE.md`, `briefs/overture-app-brief.md` [F10]). **(verified from the docs; the gate itself is run by every arc)**

**[F05] The nudge is what acts cannot say.** Every act (`fly`, `appear`, `move`, `tuck`, `exit`, `blink`, `type`) is timed on its own shape; none responds to another shape arriving. Each window's nudge is a push away from the window that just landed, by direction between their centres, decaying over 0.14 s (`Pile.pose`). The other parts have act equivalents: `fly` for the flights, `move` to a slot, `exit` for the thrown-clear, `appear` for the numerals. **(verified by reading; no rewrite was attempted)**

**[F06] The timeline shows `pile` as a line, not rows.** A `choreography = "pile"` scene is a `Pile`, not a `Scene`, with no schedule; the timeline shows no rows and one line saying so, and plays and scrubs it (`briefs/liven-timeline-brief.md` [B15], [F11]). **(verified)**

---

## Decisions {#decisions}

**[B01] A preset is a named bundle shipped inside the app, installed into the library.** It holds `styles/`, `props/` and `templates/`, laid out as the library is, and a short manifest naming the shape kinds and choreographies it brings. Settings ▸ General gets a Presets row listing each with Install or Remove. Install copies its files into the library (asking for a library first where none is set), listing any it would replace that differ. Remove takes away the files it installed that are still byte for byte what it installed, and leaves any the user changed, saying which. Which presets are installed is kept in the app's defaults. A preset is files and a list of names because the shape kinds are Swift and cannot be carried in a folder.

**[B02] Tug is the first preset.** It holds the two overture styles (from the copies `Tests/LivenKitTests/Fixtures/vids/` already has, copied out and never edited in place), the `tug` look written out as a style file, and names the kinds `pill`, `mark` and `wave` and the choreography `pile` [F01], [F03]. Props and templates join it when they are made; it starts with none.

*Settled while building it (2026-11-21):* the two overture styles are `tug.toml` and `paper.toml`, and `vids`' `tug.toml` already is the `tug` look written out: every value it holds is `Style`'s default, which a test asserts. So the preset's `styles/` holds two files, `tug.toml` and `paper.toml`, not three; a third file named `tug` would collide with the first. The preset lives at `App/Presets/tug/`, its manifest is `preset.toml` (`name`, `about`, `kinds`, `choreographies`).

**[B03] The engine is unchanged: every kind, every look and `pile` still draw, preset or not.** A scene that names `pill` or `choreography = "pile"` opens, plays, edits and exports whether the Tug preset is installed or not; a scene naming no style is still drawn in `tug`; `liven`'s `styles/overture` default stays. This is what keeps `vids` and the posted Shorts' frames exactly where they are [F02], [F04]. A preset governs what the app *offers*, not what it draws.

**[B04] What the app offers follows the installed presets.** Insert's shape kinds, the toolbar's Shape pull-down and the inspector's kind choices list `pill`, `mark` and `wave` only while the Tug preset is installed. A scene already using one shows its fields as now, with the preset's name beside the kind.

**[B05] Liven gains a look of its own, `liven`, and New writes it.** **(my call on the name)** A built-in style with the same palette role names as `tug`, so every shape and every existing file draws in it, a neutral ground and the system font. New and New from Template's untitled path write `[style] name = "liven"` explicitly, so a new scene never depends on the fallback. The fallback for a file that names nothing stays `tug` [B03]. The look's values are judged by eye in the arc and shown to the user before it lands. Settings' New scenes look pop-up (`liven-settings-toolbar-brief.md` [B03]) lists `liven` and the library's styles.

*Settled while building it (2026-11-21):* File ▸ New writes the look Settings ▸ General's New scenes look pop-up names, `liven` until another is chosen. A template that names no style was drawn, and is pictured in the library panel, in `tug`, the fallback; New from Template writes `[style] name = "tug"` into its scene, so the scene names its look outright, as this decision wants, and still looks as the template it was chosen from did. A template that names a style keeps it. The `liven` look's face is the system's bold, written `font = "system"`.

**[B06] `pile` stays code, belongs to the Tug preset, and is not rewritten as shapes and acts.** A rewrite cannot reproduce `short-layout`'s frames byte for byte, and those frames are held by the gate [F04]; and its nudge is the one part acts cannot say [F05]. The general app offers no `choreography`; New from Template is the way to a pile when the preset brings one.

**[B07] `pile`'s times are edited on the timeline, which makes it fully editable.** Its file says nothing but times and cells [F03], so the timeline draws one row per window, "window 1" to "window 6", each with a bar from its take-off (`land` − 0.42 s) to its `land`, and the markers `snap`, `until` and the fade's end on the ruler where beats stand. A bar's drag writes that window's entry of `lands`; a marker's drag writes `snap`, `until`, or `fade` as the length past `until`; each is one undo step, snapping as beats and bars do, and a time the engine refuses is refused with its words. The Document pane names the five cells a pile needs and says which the bindings give. This replaces the one line of [F06].

*Settled while building it (2026-11-21):* `Pile` checks nothing about its times' order, so there is no time a drag writes that the engine refuses; the drags keep within what it draws instead (no window takes off before 0, `snap` not before 0, `until` not before `snap`, `fade` not under 0), and anything else the engine says about an edited file reaches the bar through the one edit path as every scene's edit does. A window is no thing on the canvas, so a click on its bar or its name selects that bar alone; Delete refuses ("A pile's windows and times are moved, not removed"), the arrows move it, and its markers keep their names. Without an `end`, the Document pane shows a pile no End field.

**[B08] The nudge is recorded as Bingo's first case, and Bingo stays deferred.** Bingo is the language the user named after Director's Lingo. What it is for is behaviour acts and beats cannot express, and `pile`'s nudge is the first concrete instance: a shape that answers another shape's arrival, by their positions, after the fact [F05]. `docs/liven.md`'s choreography section records it as that, so the case is waiting when the language is taken up. Nothing of a language is designed or built here.

---

## Non-goals {#non-goals}

- **Bingo.** Deferred by the user; [B08] only records its first case.
- **Rewriting `pile` as shapes and acts.** Rejected [B06].
- **Removing a kind, a look or `pile` from the engine, or changing the no-style fallback.** Rejected: it would move posted frames and break `vids` [B03].
- **Changing `liven`'s `styles/overture` default.** It is the command's, used by `vids`, and stays [F02].
- **Distribution, signing and a licence.** The user has set them aside; a preset makes the published app's contents a choice, which is all this brief does toward it.

---

## Exit {#exit}

**An arc** in this repo, after the Score's and the settings arc. Its shape, as raw material: the preset format, its manifest and Install and Remove, with the Presets row in Settings ▸ General [B01]; the Tug preset's contents [B02]; the app's offers following installed presets [B04]; the `liven` look and New writing it, looked at by eye before it lands [B05]; then `pile` on the timeline, its rows, markers and drags, and its cells in the Document pane [B06], [B07]; and the docs' record of the nudge as Bingo's first case [B08]. Logic goes in `LivenAppCore` with tests (what Install copies and Remove leaves; which kinds are offered; what a drag on a pile's bar or marker writes). `docs/liven.md` and `CLAUDE.md` are brought up to date, and `briefs/overture-app-brief.md`'s and `briefs/liven-brief.md`'s open questions on the Tug parts and on `pile` are marked settled here. The proof is `swift test`, `./check-frames` printing `1149 frames, 0 differ`, and the built app: the Tug preset installed and removed, `pill` offered only while it is, a new scene in the `liven` look, and `short-layout`'s overture (from a `vids` checkout) opened with its windows and markers on the timeline and one land dragged and undone.

<!-- brief-skeleton v1 -->

# The Score: the timeline leaned toward Director

**Purpose:** The timeline works but is thin. The user wants it to feel like Macromedia Director's Score: time topmost on the ruler with the beats under it, and the Score's working habits (frame numbers, keyframes you can see, rows you can hide and lock, onion skin, draw order by dragging, and bars that cut, copy and paste).

---

## Purpose {#purpose}

All seven stages of `briefs/overture-app-brief.md` have landed (the last as `ac88981`, 2026-11-21). Looking at the app afterwards, the user wrote on 2026-11-21:

> I freaking *loved* working in Macromedia Director back in the day. This feels a little like it, and to the extent that it does, *I am down for it*. But... can we lean in more to the ethos of Director? You know: beefing up the timeline; making the time values topmost in the timeline. beats should go below it.

Offered six things the Score had, they answered "OMG. Do *all* of these!", and of "time on top, beats below": "Just do this." On whether a hidden row still exports, they chose Director's model: a hidden channel does not play, so a hidden row is not in the export.

This is the first of four briefs from that review, and the one to land first: `liven-settings-toolbar-brief.md` gives the settings this one adds a pane of their own, and `liven-tug-preset-brief.md` puts `pile`'s times on the ruler this one rebuilds.

---

## Evidence {#evidence}

**[F01] The beats sit above the seconds.** `TimelineHeights.ruler` is `beatBand + 24`, and `beatBand` (16 pt) is the band of the markers' names "over the seconds, so a marker's name never covers a second's" (`Sources/LivenAppCore/TimelineScale.swift:69–73`). Stills share the band. Seen in the built app on 2026-11-21: `plug`, `chirp`, `telnet` above `0.0 … 7.0`. **(verified)**

**[F02] The ruler speaks seconds only.** `TimelineScale.label(_:step:)` writes whole seconds as "3 s" and fractions below; the strip's readout is "6.90 s frame 207 / 207". There is no frame-numbered or timecode ruler. **(verified)**

**[F03] An act has two poses, not keyframes.** The acts (`docs/liven.md`, "The acts, in order") are `fly` (take-off to `land`), `appear` (`at` over `dur`), `move` (one table or a list, each `at` over `dur`, with `stagger`), `tuck`, `exit`, and the gates `blink` (dark and lit spells) and `type` (from `at` over `dur` or at `cps`). The timeline draws each as a bar on a row's main lane, gates on a strip under it (`TimelineRow.bars`, `.gates`, `Sources/LivenAppCore/TimelineRows.swift`), with handles at a bar's ends (`TimelineDragging`). **(verified)**

**[F04] Draw order is file order.** "Shapes stay one `[[shape]]` list and are drawn in file order, whichever group each is in; a group is named by its children and does not hold them" (`docs/liven.md`). Timeline rows are in file order, a group's row standing where its first child does. Arrange's four orders already move entries of the list (`Arranging.arrange`), and `SceneFile` moves an entry of an array of tables. **(verified)**

**[F05] The engine refuses a key it does not know.** `Scene.init` checks its top-level keys with `t.only`, and a shape's keys are checked against its kind's. Neither `hide` nor `lock` is a key today. **(verified, `Sources/LivenKit/Scene.swift:97`; grep)**

**[F06] Frames are drawn on one queue.** Playback draws off the main thread one frame at a time (`FrameScheduler`) into a byte-bounded cache (`FrameCache`), and exports draw on the same queue (`DocumentWindowController.swift`, header). **(verified)**

**[F07] Selection and the timeline are one.** A click on a row, a bar, a marker or empty rows goes through `TimelinePicking`; Delete and the arrows on an act, beat or still are `TimelineParts`; snapping is `TimelineSnapping`. **(verified)**

---

## Decisions {#decisions}

**[B01] Time is the top band of the ruler; beats and stills are the band under it.** The user's words. The ticks and their labels head the timeline, and the markers' names sit beneath, nearer the rows they time. The end marker goes with the beats. The playhead's head stays on the time band.

**[B02] The ruler counts in seconds, frames or timecode, chosen under View ▸ Ruler Units.** Frames are numbered from 0, as the app already numbers them; timecode is `HH:MM:SS:FF` at the scene's rate. The strip's readout follows the choice. The choice is app-wide and remembered. A typed time anywhere in the app is still read as the scene writes it; the units change only what is shown.

**[B03] An act's keyframes are its poses' times, drawn as dots in its bar.** A `fly` has two (take-off, `land`), an `appear` and each step of a `move`, `tuck` and `exit` two (start, end), a `blink` one at each change of dark and lit, a `type` two. A click on a dot puts the playhead on it and selects the act; a drag writes that time, snapping as a bar's handle does [F07], so the handles of today become dots. Dots smaller than a bar's ends at the current zoom are not drawn. This is the honest reading of "keyframes" in a scene that has acts, not keyframes [F03].

**[B04] Hide is written in the scene and leaves every picture: the canvas, the app's exports and `liven`'s.** The user's choice, Director's model. A shape or group takes `hide = true`; the engine draws nothing of it, nor of anything in a hidden group, and a hidden prop's use draws nothing of the prop. It is in the file because the export, `liven render` and `liven export` read the file and must agree with the canvas. A hidden row keeps its row, its bars and its acts in the schedule, greyed; the eye in the names column writes and removes the key, one undo step each. The export sheet says how many things are hidden. The engine change moves no posted frame: no posted scene has the key, and `./check-frames` holds it.

**[B05] Lock is written in the scene too, and the engine ignores it.** **(my call)** A locked thing cannot be selected or dragged on the canvas or the timeline, and its inspector fields are greyed; it still draws and plays. It is a key (`lock = true`) rather than per-file memory in the app's defaults because a row's address moves with every reorder [B07] and a copy of the file should keep it, as Director's locked sprites stayed locked. The engine accepts the key and draws as if it were absent.

**[B06] Onion skin ghosts the frames around the playhead while the scene is paused.** View ▸ Onion Skin turns it on for the window; a count before and after (1 to 5, default 2) and a step in frames (default 1) are app settings. The ghosts are drawn translucent, tinted one way for before and another for after, behind the current frame. They are drawn on the frame queue after the frame asked for, so scrubbing never waits on them, and none is drawn while playing [F06]. Hidden things are not ghosted [B04].

**[B07] Draw order changes by dragging a row up or down among its siblings.** A dragged row moves its `[[shape]]` entry, and a group's row moves every entry of the group together, as Arrange does [F04]; the canvas redraws in the new order, one undo step. The drag goes among the rows of the same group only; moving a thing into or out of a group stays with its `in` key and Arrange. The first row is drawn first, under the rest, as file order says; the timeline does not invert it to look like Director's channel numbers.

**[B08] Bars cut, copy and paste.** A selected act's bar is its act's table. Copy puts it on the pasteboard as the TOML text of that table (and a private type carrying its address and source file); Cut is Copy and Delete. Paste puts it on the selected row with its start at the playhead and its length kept: its start is written as the beat it was on when the playhead is on that beat, else in seconds, and every other time in the act moves by the same amount. An act a shape may have once, pasted on a row that has one, replaces it, one undo step, and a line says so; a `move` is added to the row's list in time order. A `type` pasted on a row that is not a `text` is refused, saying why. Pasting TOML text from another document or from an editor works the same, so long as it reads as one act.

---

## Non-goals {#non-goals}

- **Bingo.** The language is wanted and deferred (`liven-tug-preset-brief.md` records its first case). Nothing here adds behaviour that acts and beats cannot say.
- **Keyframes as a new model.** Acts stay the engine's vocabulary [B03]; no per-property keyframe tracks are added.
- **Hide as editing state only.** Considered and rejected by the user in favour of Director's model [B04].
- **Dragging rows into and out of groups.** Grouping stays with `in` and Arrange [B07].
- **Settings UI for the new settings.** Ruler units and onion skin get menu items here; their place in Settings is `liven-settings-toolbar-brief.md`'s.

---

## Exit {#exit}

**An arc** in this repo. Its shape, as raw material: the ruler's bands swapped [B01] first, on its own, since the user asked for it plainly; then ruler units [B02]; then the keyframe dots replacing the handles [B03]; then the engine's `hide` and `lock` keys with their tests and the frame gate, and the eye and lock in the names column [B04], [B05]; then row drags [B07]; then cut, copy and paste [B08]; then onion skin [B06]. Logic goes in `LivenAppCore` with tests as the timeline's does now; `docs/liven.md`'s "The app" and the scene reference gain `hide` and `lock`; `CLAUDE.md`'s layout names any new file. The proof is `swift test`, `./check-frames` printing `1149 frames, 0 differ`, and the built app opened on `Examples/chirp.toml`, each feature seen working.

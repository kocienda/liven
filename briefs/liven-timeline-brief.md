<!-- brief-skeleton v1 -->

# The timeline: a row per thing, a bar per act and beats on a ruler, in place of the scrubber

**Purpose:** Liven.app places and styles what is on its canvas, but when anything happens is still a number typed into a field or a text file: nothing in the window shows a scene's acts against one another, and a beat cannot be moved by hand. The user wants a timeline under the canvas where acts are bars and beats are markers, and dragging either changes the file.

---

## Purpose {#purpose}

This is the third of stage 5's three arcs (`briefs/liven-editing-brief.md`, [B01]: the canvas, the inspector, the timeline). The canvas landed as `d7f331b`, the prompt as `326ad6a` and the inspector as `0550994`. That brief's [B12] says what the timeline is:

> The timeline is a row per shape or group and a bar per act. Under the canvas, in place of the plain scrubber: the playhead across all rows, each act (`fly`, `appear`, `move`, `tuck`, `exit`, `blink`, `type`) a bar from its start to its end, and the `[beats]` as markers on a ruler. Dragging a beat writes its value and moves every act timed to it; dragging a bar whose time is a number writes the number, and one timed to a beat changes its offset; dragging a bar's end writes its duration. No waveform and no audio. Selection is shared with the canvas and the inspector.

Its Exit says the timeline is opened "on a short brief of its own that cites this one, written when the arc before it has landed and its code can be read". This is that brief. The inspector's brief left it one more thing (`briefs/liven-inspector-brief.md`, Non-goals): "bars to drag, beats on a ruler and the `[beats]` table as something to edit are the third arc".

The user, 2026-11-20, for this brief: "a row per shape or group, a bar per act (fly, appear, move, tuck, exit, blink, type), beats as draggable markers on a ruler, the playhead across all rows, selection shared with the canvas and inspector, and every drag written back through SceneFile as one saved, undoable edit. It replaces the plain scrubber. No waveform and no sound." They also asked that nothing be put to them as a question: where a point was undecided, the option I would recommend is written below as a decision marked **my call**, and those are listed again under Open Questions for the user to overrule.

`briefs/liven-editing-brief.md` governs wherever this brief is silent: selection [B05], one edit and one save [B08], a file changed underneath [B09], undo [B10]. So does `briefs/liven-inspector-brief.md` for what an act's keys are and how a template's act is treated [B09].

---

## Evidence {#evidence}

**[F01] The scrubber is one slider in a 40 pt strip, and the window is laid out around that height.** `Sources/LivenApp/TransportView.swift` (94 lines): a play button, an `NSSlider` from frame 0 to the last, a readout (`1.23 s   frame 37 / 207`) and a loop toggle, `height = 40`, every control refusing first responder "so Space and the arrows always reach the Playback menu". It holds no state: the controller calls `update(frame:timeline:playing:looping:enabled:)` and hears `onPlay`, `onLoop` and `onScrub`. `DocumentWindowController` pins canvas, transport and prompt top to bottom, left of the inspector, sizes a new window as the canvas plus `TransportView.height` plus `PromptView.restingHeight`, and keeps the canvas at least 80 pt tall. **(verified)**

**[F02] "Timeline" is already a type, and it means the frame clock.** `Sources/LivenAppCore/Playback.swift` has `struct Timeline` (fps, frames, `frame(at:)`, `time(of:)`, `step`, `clamp`), and the controller's `timeline` property is one. **(verified)**

**[F03] The engine knows every act's times and tells nobody.** `Scene` (`Sources/LivenKit/Scene.swift`) keeps `actors`, `groups` and `beats` internal. An `Actor` holds `enter` (`.still`, `.fly`, `.appear`), `moves`, `tuck`, `exit`, `blink`, `type`, its `index`, its `parent` and its `address` in the file (nil for a shape a prop file holds); a `Move` holds its own `address`. Times are resolved once, in `init`, by the local function `time(_:_:)`: a number, a beat's name, or a name and an offset split at the first `+` or `-` after the first character; a name that is only digits reads as seconds. What is public is `until`, `summary` (lines of text) and `layout(at:)`, which gives outlines and holders at one time and no times. **(verified)**

**[F04] When each act starts and ends, as `pose`, `holders`, `dark` and `typed` have it.**

| Act | Starts | Ends | The keys behind them |
|---|---|---|---|
| `fly` | `land − flight` | `land` | `land` is the time key and is the end; `flight` falls back on the style's `[motion]` |
| `appear` | `at` (drawn from `at + 0.3·dur`) | `at + 1.2·dur`, when it has grown to its size | `dur` falls back on `[motion]`'s move |
| `move` | `at + index·stagger` | start `+ dur` | `dur` falls back on `[motion]`'s move |
| `tuck` | `at + index·stagger`; with no `at`, the beat `snap` | start `+ dur` | `dur` falls back on `[motion]`'s tuck |
| `exit` | `at` | `at + dur` | `dur` falls back on `[motion]`'s flight |
| `blink` | `at` | the end of the last dark: `at + (count − 1)·(on + off) + off`; with `stay = false` the last dark never ends and the thing is gone from `at + (count − 1)·(on + off)` | no duration key; `on` 0.5, `off` 0.4, `count` 3 |
| `type` | `at` | when the last character is there, `at + (n − 1) / cps` | `cps` (20), or `dur` with `cps = n / dur`; never both |

`index` is the shape's place among the shapes unless the file says `index`. A thing with neither `fly` nor `appear` is there from 0. When a thing leaves for good is `Scene.gone`: the earliest of its own leavings and those of every group it is in. The scene's length is `end` where the file says it, and otherwise the last leaving, with a throw when a shape never leaves. **(verified by reading; the table was not run against a scene)**

**[F05] How times are written in the scenes on hand.** In `Examples/` and `Tests/LivenKitTests/Fixtures/vids/`: numbers (`0.18`, `5.46`), a beat's name (`"part"`, `"telnet"`, `land = "plug"`), and a beat with an offset (`"telnet+1.6"`, `"chirp+0.15"`, `"telnet+2.14"`), to at most two places. `[beats]` tables hold one to three names (`plug`, `chirp`, `telnet`; `part`, `snap`; `count`, `answer`, `out`). Templates give parts of acts: `short-status.toml`'s `[template.popup]` has `fly = { flight = 0.42, … }` and `tuck = { dur = 0.55, stagger = 0.12, light = true }`, the shape supplying the rest, and the engine merges the two tables. `docs/liven.md`: "Times inside a prop are the scene's: seconds, or the scene's beats, usually handed in as a param". **(verified, by `grep` over those files)**

**[F06] The inspector already reads and writes acts through the file, by row.** `Sources/LivenAppCore/Acting.swift`: `names` (the seven, in the engine's order), `groupNames` (five), `keys(of:group:)`, `timeKey` (`land` for a fly, `at` otherwise), `rows(of:in:)` giving each act's `address` and the `template` that gives it where the thing does not write it, `set(_:to:in:of:)` naming its edit "Move At" or "Fly Land", `remove`, and `own`, which refuses a template's act ("change it there, in the text"). A row's address is the thing's own table when the thing writes the act at all, even where a template gives some of its keys. A new time is written with `Placing.hundredths`: two places, whole where it is whole. `ActsPane` keeps the set of open rows by `Row.id` while the selection stands. **(verified)**

**[F07] The edit path takes any `Edit`, and a preview draws the edited file.** `Document.perform(_:)` makes the edit, refuses one that does not read, saves with the guarded save, re-applies or drops on `ChangedOnDisk`, records one undo step and tells the window (`documentReloaded()`). `Document.preview(_:)` makes the edit on a copy and returns the `LoadedScene` it draws, unsaved: the canvas shows it during a drag, and a new `Scene` comes with it on every tick. `Edit.needs` lists the addresses that must still be there for a re-apply. **(verified, `Document.swift`, `Sources/LivenAppCore/Editing.swift`)**

**[F08] `SceneFile` can set a beat and cannot rename one.** `set` changes a value in place or adds a missing key to a table "as a new line after its last key line"; `remove` takes a key line with its trailing comment. An address reaches a beat (`beats.plug`). There is no edit that changes a key's name, so a rename would be a remove and a set, which moves the line to the table's end and drops its comment. Whether `set` at `beats.<name>` makes the `[beats]` table in a file that has none was not established. A table's keys come back without their order (`briefs/liven-inspector-brief.md`, [B13] as built). **(verified, `SceneFile.swift`, but for the one point marked)**

**[F09] Selection is things, by address, with a scope; keys go to the canvas.** `Selection` holds `addresses` and the `scope` gone into, and `init(_:scope:)` makes one outright. The controller owns it privately, tells the inspector on a reload, a click and a step of the playhead, and not while playing. The canvas is the window's first responder: Delete calls `deleteSelection`, which deletes the selected shapes, and the arrows call `nudge`, which moves the selection a pixel and otherwise falls through to stepping a frame. The Playback items on the arrows, Home and End are disabled while text has the keyboard. **(verified)**

**[F10] The menu bar's keys in use.** ⌘N, ⌘O, ⌘E with ⇧ and ⌥, ⌘W, ⌘Z, ⇧⌘Z, ⌘C, ⌘A, ⌘D, ⌥⌘I (Hide Inspector), ⌘, and Playback's Space, arrows, Home and End. ⌥⌘T is free. **(verified for the app, File, Edit and View menus in `LivenApp.swift`; the Playback and Arrange menus' keys are from the briefs, not read)**

**[F11] Some scenes have nothing to make rows from.** A `.json` scene has no `SceneFile` (`LoadedScene.file` is nil). A `choreography = "pile"` scene is a `Pile`, not a `Scene`, and has no layout. A file that does not read keeps its last drawing under the bar. All three play and scrub today. **(verified, `SceneLoad.swift`, `Drawing.swift`, the controller's `layout`)**

---

## Decisions {#decisions}

**[B01] The engine says when things happen, by address.** `LivenKit` gains a public, read-only schedule of a scene, beside its layout: the scene's length; each beat's name and time; and for each shape and group the file writes, its address, the group it is in, when it arrives and when it leaves for good, and its acts in the engine's order, each with its name, which move it is, its start and its end as [F04] has them, and for a blink its dark spells. It is made once per drawing, not per time. It is read from the same `Actor`s the frames are drawn from and changes no drawing code, which `./check-frames` proves at `1149 frames, 0 differ`. **My call**: the engine, not the app, works the times out. The app could read them from the file, but that would write a second copy of the beat arithmetic, the stagger by index, the template merge, the prop expansion and the style's fallbacks [F03], [F04], [F05], and the two would drift. It is the same reasoning as `briefs/liven-editing-brief.md`, [B04]. The type is named for what it is and not `Timeline`, which is taken [F02]; the app's view and its logic take "Timeline" in their names with a word after it.

**[B02] The timeline takes the transport's place, as a strip, a ruler and rows.** Top to bottom, between the canvas and the prompt, left of the inspector [F01]:

- *The strip*, 28 pt: play and pause, the readout, the loop toggle, as the transport has them, and a zoom slider at the right. The `NSSlider` scrubber goes.
- *The ruler*, 40 pt: a 16 pt band on top for the beats' markers with their names [B08] and the end's [B09], and under it 24 pt of seconds with ticks and the playhead's head. A marker's name never covers a second's (revised in the walk at the user's word: tags drawn over the seconds smashed into them). A press on the ruler that is not on a marker puts the playhead there, and a drag scrubs, pausing first, as the slider did.
- *The rows*, 22 pt each, in a vertical scroller: a 160 pt column of names at the left that does not scroll sideways, and the lanes to its right on the ruler's scale.

The playhead is one line from the ruler down through every row, and it moves while the scene plays. The boundary between the canvas and the timeline drags, the canvas keeping its 80 pt; the height is kept in the defaults, for all windows, and starts at the strip, the ruler and six rows. A new window is taller by the difference from the old 40 pt. View ▸ Hide Timeline (⌥⌘T [F10]) folds it to the strip and the ruler, which still scrub and still show the beats, so playback never loses its controls. **My call**: all the measurements (Phraso and Keynote have no timeline to copy them from), the fold that keeps the ruler, and the key.

**[B03] The scale fits the scene, and holds still during a drag.** At rest the ruler shows the whole scene and half a second past its end, greyed, so there is somewhere to drag a bar beyond the end. The zoom slider, and a pinch, widen it up to a frame every 8 pt, with a horizontal scroller. While a drag is under way the scale is the one the press found, whatever the scene's length becomes in the preview; it fits again when the mouse comes up. **My call**.

**[B04] A row is a thing the scene file writes, in file order, groups holding their children.** One row for each `[[shape]]` entry and each `[group.<name>]`. Top-level things run top to bottom in the order of the file's shapes, which is the draw order, back to front. A group's row stands where its first child stands and its children are indented under it, in file order, groups in groups likewise; a group with no children comes last. A group's row has a disclosure triangle, open to start with, kept while the window is open. A prop's use is one row with the use's own acts and cannot be opened: its shapes are the prop file's (`briefs/liven-editing-brief.md`, [B05]). A row's name is the thing's `id` where it has one and otherwise its kind, followed for a `text` or a `pill` by its words, with the address in caption type (`shape[7]`); a group's is its name, a prop's use the prop's name. **My call**: file order with the first shape at the top, so the rows read as the file and the engine's `summary` do, where a layers panel would put the front at the top; and the row names.

**[B05] A row has a lane for what moves the thing and a strip for what gates it.** The main lane, 14 pt of the row, holds `fly` or `appear`, each `move`, `tuck` and `exit` as bars from start to end [F04], labelled with the act's name where it fits (`move 2` where there are several). Under it a 4 pt strip holds `blink`, drawn as its dark spells, and `type`. Behind both a faint band runs from when the thing arrives to when it leaves for good [B01], so a shape with no acts, there from 0 to the end, still shows on its row, and a child shows its group's leaving. Bars that overlap on the main lane are drawn in the engine's order, later over earlier, and a press takes the one on top. A bar narrower than 6 pt is drawn 6 pt wide. Bars are tinted by what the act does (arriving, moving, leaving, gating) in system colours that follow light and dark. **My call**: two lanes and no stacking, so every row is one height; and the tints.

**[B06] Dragging a bar's body moves the act in time, in the terms its time is written in.** The drag is a change in seconds, added to what the file says:

- a number is written as the number, to two places [F06];
- a beat, or a beat and an offset, keeps the beat and changes the offset (`"telnet+1.6"` to `"telnet+1.75"`, `"plug"` to `"plug-0.2"`), and an offset that comes to nothing is written as the bare name [F05];
- a `tuck` with no `at` is timed to `snap` [F04], so it gains `at = "snap+…"`.

The key is the act's time key: `land` for a fly, `at` for the rest [F06]. A staggered act is moved by the same change, since its bar stands at `at + index·stagger`. A bar is never untied from its beat by a drag, nor tied to one by being dropped on it; the inspector's time field does both, by typing. What a time's text is, and what a change of seconds makes of it, is one small piece of logic in `LivenAppCore`, the engine's reading of a time [F03] written the other way round. **My call**: a drag never changes which beat a bar is timed to.

**[B07] Dragging a bar's end writes the key that sets its length.**

| Act | The end that drags | What is written |
|---|---|---|
| `fly` | its start, since `land` is its end | `flight` = `land` − the start |
| `appear` | its end | `dur` = (the end − `at`) ÷ 1.2 |
| `move`, `tuck`, `exit` | its end | `dur` = the end − the start |
| `type` | its end | `dur` where the file says `dur`, otherwise `cps`, so that the last character arrives where the end was dropped |
| `blink` | neither | its length is `on`, `off` and `count`, which are the inspector's |

Lengths are written to two places and never less than 0.01. A key the file did not say (a duration the style gave) is added to the act's own table. **My call**: a fly's start is its handle; an appear's bar is the engine's whole window and so its `dur` is the span over 1.2; a blink has no handle.

**[B08] Beats are markers on the ruler, and the `[beats]` table is edited there.** Each beat is a marker at its time with its name beside it. Dragging one writes `beats.<name>`, to two places and not below 0; every act timed to it moves in the preview and in the file, a prop's included, because the engine reads the file again [F05], [F07]. Timeline ▸ Add Beat at Playhead, and a double-click on empty ruler, add a beat at that time named `beat`, `beat2` and so on, and open its name for typing. A double-click on a marker's name renames it: the key and every time in the scene file that names it (each act's time key on shapes and groups, and `end` and `clear`) change in one edit. A marker is selected by a click and removed by Delete [B11]. The engine's reading is the only rule: a beat removed or renamed while something still names it (a prop's param, say) does not read, so the edit is refused and the bar says why in the engine's words. A name is letters, digits and `_`, since a `+` or `-` would be read as an offset [F03]. **My call**: adding, renaming and removing are in this arc, since the inspector's brief left the table to it; and the default name.

**[B09] The end is a marker where the file says `end`.** Where the file has `end`, the ruler shows it as a marker at the scene's right edge, dragged as a bar's time is [B06]: a number, or a beat's offset. Where the file has none the scene's length is worked out [F04], the edge is drawn plain, and it does not drag; the inspector's document pane is where `end` is first written. **My call**.

**[B10] `SceneFile` gains one edit: a key renamed in place.** The key's characters change and nothing else of its line does, so a beat keeps its place in the table and its trailing comment [F08]. It comes with `SceneFile`'s kind of test: the text before and after, and the round trip over the fixture corpus unchanged. If `set` does not make a `[beats]` table in a file that has none [F08], the arc makes it do so, with a test, since Add Beat needs it. **My call**: one small edit in the file reader, as the inspector's arc added `wrap`, in place of a remove and a set.

**[B11] Selection is shared, and the timeline adds a part of a thing to it.** A click on a row's name selects that thing exactly as a click on the canvas does: the same `Selection`, its scope set to the group the row is in, Shift adding within that scope [F09]. The canvas outlines it and the inspector shows it, and a thing selected on the canvas or by Insert has its row highlighted and scrolled into view. A click on a bar selects its thing and, as well, that act; the inspector opens that act's row in its Acts pane [F06]. A click on a beat's marker selects the beat and leaves the things selected as they were. The selected act or beat is the controller's, beside `Selection`, and is dropped by any click on the canvas, on a row's name or on empty timeline; a click on empty rows clears the selection as empty canvas does. While an act or a beat is selected, Delete removes it ("Remove Move" through `Acting.remove`, "Remove Beat") and not the shape, and ← and → move it by 0.01 s, 0.1 s with Shift, saved at once; otherwise both keys do what they do now. The timeline takes no keyboard of its own: the canvas keeps it, as with the transport [F01]. **My call**: Delete and the arrows follow the selected bar or beat, so that pressing Delete on a selected bar never deletes its shape.

**[B12] Every drag is one edit, saved when the mouse comes up.** Through `Document.perform` [F07]: one `Edit`, one guarded save, one undo step, with `needs` naming the thing, or `beats.<name>`. During the drag the edit is previewed: the canvas shows the frame at the playhead from the edited text, and the timeline redraws from the preview's schedule [B01]. The edits take the inspector's names for the same keys ("Move At", "Fly Land", "Move Duration", "Fly Flight" [F06]); a beat's are "Move Beat", "Add Beat", "Rename Beat" and "Remove Beat". A press that does not travel 3 pt is a click and writes nothing, as on the canvas. A drag the engine refuses is not saved and the bar says why. A file changed underneath is handled as any edit is (`briefs/liven-editing-brief.md`, [B09]).

**[B13] A drag snaps to the times already in the scene.** Within 6 pt: the playhead, a beat, the end, 0, and the starts and ends of other bars, with a guide line down the rows where it does; ⌘ suspends it, as on the canvas. Otherwise the time is whatever two places of a second the mouse is at. **My call**: hundredths, as the scenes on hand are written [F05], and not whole frames.

**[B14] A template's act is shown and not dragged, and a prop's shapes have no rows.** An act the thing does not write at all is drawn hatched, and a drag is refused in the bar with the inspector's words [F06]. Where the thing writes the act and its template gives some of its keys, the drag writes the thing's own table, a key the template gave included, and never the template (`briefs/liven-editing-brief.md`, [B07]).

**[B15] A scene with nothing to edit still plays from the timeline.** For a `pile` choreography there are no rows and one line saying so; for a `.json` scene the rows and bars are shown from the schedule and no drag writes, with one line saying why; for a file that does not read, the last drawing's timeline stays, greyed, under the bar [F11]. In all three the strip and the ruler play and scrub as the transport did.

**[B16] The arc is proven as the two before it were.** In `LivenKit`: the schedule's tests over `Examples/hello.toml`, `Examples/chirp.toml` and the fixture corpus, each act's start and end against [F04] and against the frames (a thing in motion in `layout(at:)` exactly inside its bar); the rename edit's tests; `./check-frames` at `1149 frames, 0 differ`. In `LivenAppCore`, without a window, against the text of real examples before and after: what a change of seconds writes for a number, a beat, a beat with an offset, a negative offset and a tuck with no `at` [B06]; what each act's end writes [B07]; a beat moved, added, renamed (every time that named it following) and removed, and the refusals [B08]; the rows and their order for a scene with groups, nested groups and a prop's use [B04]; snapping [B13]; the selected part and what Delete acts on [B11]. Then the app, built with `Scripts/bundle-app.sh` and driven: in `Examples/chirp.toml` a beat dragged with the file's diff showing one changed value and every comment in place, and the acts timed to it moved on the canvas; a bar timed to a beat dragged, its offset changed; a move's end dragged; each undone back to the original bytes; a bar selected and deleted, the shape still there; a row clicked and the canvas and inspector showing it; the scene played with the playhead crossing the rows.

---

## Open Questions {#open-questions}

Nothing here blocks the arc. These are the calls made above without the user, each standing unless they overrule it:

- **[B01]** The times come from a new read-only schedule in the engine, not from the app reading the file.
- **[B02]** The strip, ruler and rows at 28, 40 (a 16 pt band for the markers over 24 of seconds) and 22 pt with a 160 pt name column; a dragged boundary under the canvas; View ▸ Hide Timeline on ⌥⌘T folding to the strip and the ruler.
- **[B03]** The scale fits the scene plus half a second, zooms with a slider and a pinch, and is frozen during a drag.
- **[B04]** Rows in file order with the first shape at the top; groups hold their children; a row is named by `id`, else kind.
- **[B05]** One lane for the acts that move a thing and a thin strip for `blink` and `type`, over a band showing when the thing is there; overlapping bars are not stacked.
- **[B06]** A drag changes a beat-timed act's offset and never which beat it is timed to.
- **[B07]** A fly's handle is its start and writes `flight`; an appear's end writes `dur` as the span over 1.2; a type's end writes `dur` or `cps`, whichever the file has; a blink has no handle.
- **[B08]** Adding, renaming and removing a beat are in this arc; a new beat is named `beat`.
- **[B09]** The end drags only where the file says `end`.
- **[B10]** `SceneFile` gains a rename-in-place edit.
- **[B11]** With a bar or a beat selected, Delete removes it and ← → move it by 0.01 s.
- **[B13]** A drag snaps to the scene's own times and is otherwise written to hundredths of a second, not whole frames.

One thing I did not establish and the arc must: whether `SceneFile.set` makes a `[beats]` table where a file has none [F08]. [B10] says what to do either way.

---

## Non-goals {#non-goals}

- **Sound, or a waveform.** Liven has neither (`briefs/liven-viewer-brief.md`, [B01]; `briefs/liven-editing-brief.md`, [B12]).
- **SwiftUI, or Combine.** AppKit and Core Graphics, the repo's rule; closures, the app's habit.
- **Adding an act from the timeline.** Add Act is the inspector's, at the playhead (`briefs/liven-inspector-brief.md`, [B09]); the timeline moves, sizes and removes what is there.
- **Dragging several bars at once, or a bar to another row.** A beat is how several acts move together; an act belongs to its thing.
- **Tying a bar to a beat, or untying it, by dragging.** The inspector's time field does both [B06].
- **Changing `stagger`, `index`, a blink's `on`, `off` and `count`, or any key of an act but its time and its length.** They are the inspector's fields.
- **`clear` on the ruler.** When the ground clears is one key with a default at `snap`; it is typed in the text, and a renamed beat carries it [B08].
- **Reordering rows to change the draw order.** Arrange does that (`briefs/liven-editing-brief.md`, [B06]).
- **Rows for a prop's own shapes, or editing a template's act.** A prop's file is the prop's and a template is changed in the text [B14].
- **Keyframes, curves or easing on the timeline.** An act's curve is the style's; the timeline shows when, not how.
- **Stacked sub-lanes for overlapping bars, and a rectangle selection in the timeline.** Rows stay one height [B05]; several things are selected by Shift-click or on the canvas.
- **Whole-frame quantising.** Times are written to hundredths [B13].
- **A Save command or an unsaved drag.** Every drag saves (`briefs/liven-editing-brief.md`, [B08]).
- **Named frames and stills.** Stage 6.

---

## Exit {#exit}

**An arc, the third and last of stage 5's three**: the timeline. Its shape, as raw material, in an order that leaves the app working after each: the engine's schedule with its tests and the frame gate [B01]; the strip, ruler and playhead in the transport's place, scrubbing and playing as before, with the window's new heights, the dragged boundary and View ▸ Hide Timeline [B02], [B03], [B15]; the rows with their names, lanes and bars, read-only [B04], [B05]; selection shared both ways, with the selected act opening in the inspector [B11]; a time's text and what a change of seconds writes, then the body drag with its preview and save [B06], [B12]; the ends [B07]; snapping [B13]; the beats on the ruler and their drag, then the rename edit in `SceneFile` and Add, Rename and Remove Beat [B08], [B10]; the end marker [B09]; Delete and the arrows on a selected bar or beat [B11]; a template's act and the scenes that cannot be written [B14], [B15]; then the tests and the run of [B16], with `./check-frames`.

`docs/liven.md`'s section on the app gains the timeline, and "What an edit keeps" the rename; `CLAUDE.md`'s layout names the new files and the schedule; `briefs/overture-app-brief.md`'s status says the timeline landed and stage 5 is done, with stage 6 (the style editor, stills and export formats) next.

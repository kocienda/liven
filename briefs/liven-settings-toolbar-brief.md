<!-- brief-skeleton v1 -->

# Settings, a window toolbar and the inspector, to macOS conventions

**Purpose:** The Settings window looks, in the user's words, like it was "done by an amateur", and the inspector carries an Insert pull-down that "looks very lonely" at its head and a Frame Rate field that takes any number typed. Both want rebuilding on the conventions a Mac app is judged by.

---

## Purpose {#purpose}

Looking at the app on 2026-11-21, after all seven stages had landed, the user wrote:

> we also need much better settings in the app. These look like they were done by an amateur. Dig in on better macOS UI best practices and give me a rev here.

and of the inspector:

> The *Insert* drop down looks very lonely at the top of the inspector.
> Frame rate should probably be a picker of standard values, not a box I can type any value.

The sketch made in reply (a grid layout, four panes, a window toolbar on Keynote's pattern, a Frame Rate pop-up) was approved point by point: "again, all of this!" and "approved".

This is the second of four briefs from that review. It lands after `liven-score-brief.md`, whose ruler units and onion skin settings it gives a pane, and before `liven-tug-preset-brief.md`, which adds a Presets row to the General pane this one builds.

---

## Evidence {#evidence}

**[F01] Settings is a toolbar tab view of two panes, laid out as a stack.** `SettingsWindowController` (`Sources/LivenApp/SettingsWindow.swift`) is an `NSTabViewController` with `tabStyle = .toolbar`, `toolbarStyle = .preference`, panes General and AI, and a window `[.titled, .closable]` with an autosaved frame. Seen in the built app on 2026-11-21:
- the window is one fixed size, far taller than either pane, with a large empty area under each;
- labels ("Library folder:", "Connect through:", "Path:", "Model:") stand above or beside their controls with no shared column;
- the library is the word "None" over a Choose… button and a greyed "Use No Library";
- help text is printed with literal backticks (`` `styles` ``, `` `[style] name` ``);
- the AI pane heads its Claude Code section with "Signed in as <address> · Max" in bold;
- the empty Path field has keyboard focus when the pane opens;
- Test has nowhere to show what it found. **(verified, screenshots and code)**

**[F02] The app's settings are scattered.** The defaults hold the library folder, the bindings per scene, whether the inspector, the library panel and the timeline show and its height, the AI connection with Claude Code's path and model and the API's model, the export movie format and Export Folder's choice, and the prompt's drafts and history (`Settings` extensions in `SceneLoad`, `Library`, `AIConnection`, `AnthropicAPI`, `BatchExport`, `Exporting`, `PromptEntry`, `TimelineScale`). Only the library and the AI connection have a place in Settings. **(verified)**

**[F03] The window has no toolbar, and Insert lives in the inspector.** The document window is the canvas, timeline and prompt with the inspector down the right and the library down the left; there is no `NSToolbar`. `InspectorView` heads its column with `InsertHead`, a pull-down holding the Insert menu's items, above whichever panes show; with nothing selected the inspector shows Document and Style tabs, and with a selection the panes for it (`ShapePane`, `ArrangePane`, `ActsPane`, `NotePane`, `SharedPanes`). **(verified, `InspectorView.swift`, `DocumentWindowController.swift`, the built app)**

**[F04] Frame Rate is a free field.** `DocumentPane` shows it as a number field with a stepper and the suffix "fps" (`Sources/LivenApp/DocumentPane.swift:40`); any value is written. The engine keeps `fps` as a `Double` (`Canvas.swift:39`). New writes `fps = 30` (`CanvasSizes.swift:50`). **(verified)**

**[F05] The movie writer cannot time the fractional rates.** `writeMovie` uses a timescale of `CMTimeScale(env.fps * 100)` and presents frame `f` at `f * 100` (`Sources/LivenKit/Output.swift:130,156`). At 29.97 that is 2997 ticks a second, close to but not NTSC's 30000/1001; at 23.976 the scale truncates to 2397, and the movie runs at 23.97. **(verified by reading; not run)**

---

## Decisions {#decisions}

**[B01] Every Settings pane is a form on a grid, sized to its content.** Each pane is an `NSGridView`: labels in the first column, right-aligned, ending in a colon; controls in the second, sharing one leading edge; a checkbox or a group of radios takes its label from its own title. The window is a fixed width (about 540 pt), not resizable, and animates to each pane's own height when its toolbar item is chosen; the window title is the pane's name, as now. Nothing has keyboard focus when the window opens. These are the conventions of the Mac's own apps' settings, and they are the things [F01] lists as missing.

**[B02] Help text is small, secondary, plain, and under the control it explains.** Small system type in the secondary label colour, in the control column, wrapped to it, written as a sentence a user reads, with no code formatting and no backticks. A pane carries a line of help only where a control's effect is not plain from its label.

**[B03] Settings has four panes: General, Timeline, Export and AI.** Few panes, each with several controls, rather than a pane per setting:
- **General.** *Library:* a path pop-up (`NSPathControl`, pop-up style) showing the folder's icon and name, whose menu holds the folder, Choose…, Reveal in Finder and No Library, replacing the label and two buttons. *New scenes:* the canvas size and frame rate New writes, as pop-ups of the size table and of [B07]'s rates; the look New writes joins them when `liven-tug-preset-brief.md` gives Liven a look of its own, and its Presets row joins this pane then too.
- **Timeline.** Ruler units (seconds, frames, timecode) and the onion skin's count and step, from `liven-score-brief.md`, kept in step with the View menu as the inspector's visibility is; and whether a drag snaps (beats, acts' ends, the playhead), Command still suspending it for one drag.
- **Export.** The movie format a movie export starts on, and Export Folder's choice of frames or movie, the two remembered today [F02].
- **AI.** "Connect through:" with its two radios on the grid. Under it, for the chosen connection: a status row, a coloured dot and a short state ("Signed in · Max", "Not signed in", "No key"), with the account's address in the row's tooltip, not in a heading; for Claude Code, its path as a path control showing where `claude` was found, with Choose…, and the Model pop-up; for the API, the key in a secure field with "Stored in your Keychain" beneath, and the Model pop-up. "Test Connection" shows a spinner while it runs and then, beside it, a checkmark and the time the reply took, or the error in one line.

The panel's own toggles (inspector, library, timeline folded, its height) stay in the View menu and are not repeated in Settings: they are window state, not preferences.

**[B04] The document window gains a toolbar on Keynote's pattern.** Unified with the title bar. From the left: a Library toggle (the sidebar item); Play; the Insert items, Shape (a pull-down of kinds with their symbols), Text, Symbol, Picture and Prop (a pull-down of the library's props); flexible space; and at the right the inspector's segmented control and the Inspector toggle. The items are the menu bar's own actions, so menus and toolbar never disagree; the toolbar is customizable and its configuration autosaved, as a Mac toolbar is. The Insert pull-down leaves the inspector.

**[B05] The inspector's pane is chosen in the toolbar: Format, Acts, Document.** Format shows what the selection's panes show today except its acts; Acts shows `ActsPane`; Document shows the Document and Style tabs it has now. With nothing selected, Format and Acts are disabled and Document shows. Selecting something shows Format, unless Acts was the segment last chosen with a selection, which it keeps; clicking empty canvas goes back to Document. Keynote's Format, Animate and Document are the model, and the user has asked for Keynote's inspector from the start (`briefs/liven-brief.md`, [B14]).

**[B06] Frame Rate is a pop-up of the standard rates.** 23.976, 24, 25, 29.97, 30, 50, 59.94 and 60 fps. A file whose `fps` is none of them shows its own rate as one more item at the end, marked as the file's, so opening a file never changes it; choosing a standard rate writes it. The fractional rates are written as `fps = 23.976`, `29.97`, `59.94`.

**[B07] The movie writer times the fractional rates exactly.** A rate within 0.01 of 24000/1001, 30000/1001 or 60000/1001 is written to a movie with that rational timebase; every other rate keeps today's `fps * 100` timescale, so a movie at 30 fps is written as it is now [F05]. A test writes a short movie at each fractional rate and reads its duration and frame times back. Frames are numbered as now (`Int((t * fps).rounded())`), so no PNG changes, and `./check-frames` holds.

---

## Non-goals {#non-goals}

- **SwiftUI's `Settings` scene or `Form`.** The repo is AppKit only; the grid is `NSGridView`.
- **Moving window state into Settings.** The inspector, library and timeline toggles stay in View [B03].
- **A typed frame rate.** Replaced by the pop-up [B06]; a file's own rate is kept, not offered for editing.
- **Drop-frame timecode.** The timecode ruler of `liven-score-brief.md` counts frames at the rate; drop-frame is not added.
- **Distribution, signing and notarizing.** Set aside by the user for later.

---

## Exit {#exit}

**An arc** in this repo, after the Score's. Its shape, as raw material: the fractional-rate timebase in the engine with its test and the frame gate [B07]; the Frame Rate pop-up [B06]; the Settings window rebuilt as grids with its four panes, sized to content [B01]–[B03]; the window toolbar [B04] and the inspector's segments with `InsertHead` removed [B05]. Logic that needs no window (which segment a selection shows, which rate item a file's `fps` is, the timebase for a rate) goes in `LivenAppCore` or the engine with tests. `docs/liven.md`'s "The app" is brought up to date and `CLAUDE.md`'s layout names any new file. The proof is `swift test`, `./check-frames` printing `1149 frames, 0 differ`, and the built app looked at: each Settings pane, the toolbar and its items, the segments switching with the selection, and a movie exported at 23.976 played in QuickTime at its length.

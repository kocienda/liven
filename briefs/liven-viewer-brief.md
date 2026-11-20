<!-- brief-skeleton v1 -->

# The viewer: Liven as an app that opens, plays and exports a scene

**Purpose:** Liven draws a scene only through a command, so seeing one means rendering frames to a folder and opening them. The user wants the app, and its first stage is a window that opens a scene file, plays it, scrubs it, redraws when the file changes, and exports it.

---

## Purpose {#purpose}

This is stage 4 of `briefs/overture-app-brief.md`: "The app as a viewer: open, play with sound, scrub, reload on change, export." Stages 1 to 3 are on `main`; stage 3, the file machinery, landed as `d4cce2c` on 2026-11-20.

Two things in the earlier briefs were settled by the user on 2026-11-20, when asked what stage 4 needed. On the sound the earlier brief gave the viewer:

> What are you even talking about here. Liven is a graphics app, not a sound app?

And on the question both earlier briefs carried, whether the `vhome` video waits for the app:

> STOP bothering me about `vhome`. IT WILL WAIT FOR THE APP TO BE DONE.

So what is wanted is the viewer, with no audio in it, built as the first stage of the whole app and not cut down to serve anything sooner. Where this brief differs from `briefs/overture-app-brief.md` and `briefs/liven-brief.md`, this one is later and governs.

---

## Evidence {#evidence}

**[F01] There is no app target.** `Package.swift` declares the library `LivenKit`, the command `liven` and `LivenKitTests`, on macOS 13 and later; there is no `App/`, no `Scripts/` and no Xcode project in the repo. **(verified, `Package.swift`, `ls`)**

**[F02] The engine already gives the viewer everything it draws with.** `loadDrawing(scene:style:styles:props:bindings:lenient:)` returns a `Drawing`; `Drawing.image(at:panels:)` gives a `CGImage` for any second; `env` carries the width, height and frame rate; `until` and `frames` give the length; `summary` gives the lines `liven check` prints. `writeFrames` and `writeMovie` (`Sources/LivenKit/Output.swift`) write PNG frames with alpha and a ProRes 4444 movie with alpha. **(verified, `Drawing.swift`, `Output.swift`)**

**[F03] The two writers run to the end with no way to report or stop.** `writeFrames` is a loop over every frame and `writeMovie` drives an `AVAssetWriter` to completion; neither takes a callback, so an app calling them can show no progress and cannot cancel. **(verified, `Output.swift`)**

**[F04] Drawing is close to real time, not comfortably inside it.** With the release build on this machine, `liven render Examples/chirp.toml --movie` wrote 208 frames at 1920×1080 in 6.05 s, about 29 ms a frame with the ProRes encode included, against 33 ms a frame at the scene's 30 fps; `--frames` took 8.07 s with PNG writing. Drawing alone was not measured apart from encoding. **(measured, 2026-11-20; one scene, one machine)**

**[F05] A scene may need things that are not in it.** The command takes `--styles <dir>` (else `styles/overture` under the current directory, else only the built-in `tug` look), `--props <dir>` (else `props/` beside the scene) and `--bind <file.json>` for the rects of a real picture. `./check-frames` draws the six Shorts' overtures with `--styles` and a `--bind` file each, and `vhome`'s `chirp` with `--styles` alone. `lenient`, which `liven check` uses, stands in a rect of `[0, 0, 100, 100]` for a cell that was not bound (`Canvas.swift:66`). An app has no current directory to find styles under. **(verified, `Sources/liven/main.swift`, `check-frames`, `Canvas.swift`)**

**[F06] A file that does not read is refused with a line.** `SceneFile` and `TOML.parse` throw `TOML, line N: …`, and the engine throws `LivenError` naming the key, for example ``` `group` is not a key here (known: …)```. **(verified, `Tests/LivenKitTests/SceneFileTests.swift`; the second seen from a stale binary this session)**

**[F07] Phraso's build shape is there to copy.** `/u/src/phraso` has an app target `PhrasoApp` in `Package.swift`, `Scripts/bundle-app.sh` (a SwiftPM build wrapped as `Phraso.app`, ad hoc signed, with `--debug` and `--out`), `Scripts/make-icon.sh` (draws the icon with Phraso's own engine and packs it with `sips` and `iconutil`), `App/Info.plist`, `App/AppIcon.icns` and `Phraso.xcodeproj`. Its document is an `NSDocument` subclass (`Sources/PhrasoApp/Document.swift`). **(verified by reading the files; the Xcode project was listed, not opened)**

**[F08] `SceneFile` is the app's reader and knows its file's bytes.** It reads a scene from a URL, keeps the bytes it read, and refuses a save over anything else (`Sources/LivenKit/SceneFile.swift`). Its brief left file watching and reload to this stage. **(verified)**

---

## Decisions {#decisions}

**[B01] The viewer has no sound, and neither does Liven.** The user's words above: Liven is a graphics app. The earlier brief's "play with sound" in stage 4, and the narration waveform and "live playback with sound" in its timeline ([B08] there), are withdrawn. A scene's times stay numbers and named `[beats]`; nothing in the engine or the app reads, plays or draws audio.

**[B02] `vhome` waits for the whole app.** The user's words above. The open question both earlier briefs carried is closed and is not raised again; no stage is trimmed or reordered for the video.

**[B03] The viewer does five things: open, play, scrub, reload on change, export.** It changes no file. Editing, the inspector, document settings, the style editor, stills as documents and the library are stages 5 to 7 of the earlier brief and stay there.

**[B04] It is an AppKit document app, one window per scene.** `NSDocument` and `NSWindowController`, as Phraso's is [F07], with no SwiftUI anywhere (the repo's rule). The document type is a `.toml` scene; a `.json` scene opens too, since the engine reads one. A style or prop file opened as a scene is refused with the engine's own message [F06]. The document holds a `SceneFile` [F08] beside the `Drawing`, so stage 5 edits the thing that is already open; in this stage it is read and never saved.

**[B05] The window is a canvas over a transport.** The canvas shows the current frame fitted to the window at the scene's aspect, over a checkerboard where the frame is transparent, since frames carry alpha [F02]. The transport is a play and pause button, a scrubber the length of the scene, a readout of the time and the frame number, and a loop toggle. Space plays and pauses; the left and right arrows step one frame; Home and End go to the first and last. The scrubber is plain: beats, bars and rows are stage 5's timeline.

**[B06] Playback follows a clock and drops frames rather than slowing.** The frame shown is the one for the time elapsed since play was pressed, drawn off the main thread, and a frame that is not ready in time is skipped. The argument is [F04]: drawing sits near the frame period, so a viewer that drew every frame in turn would play a heavy scene slow, and its timing is the thing being judged. Scrubbing and stepping always draw the exact frame asked for.

**[B07] The app watches the files a scene is drawn from and redraws when one changes.** The scene file, the style file it resolved and the prop files it used. An editor or a model that saves by replacing the file must still be seen, so the watch follows the path, not the open file. A reload keeps the playhead's time and whether it was playing; a time past the new end goes to the end. This is the half of the earlier brief's proposal that makes "the app and a model can alternate on one file" true before the app can edit.

**[B08] A file that stops reading keeps the last good picture and says why.** When a reload fails, the canvas keeps the drawing it had and a bar across the window shows the message with its line [F06]; the bar goes when the file reads again. A scene that fails on first open shows the message in the window, and the window stays open and watching, so fixing the file in an editor brings the picture up.

**[B09] Styles come from a folder the user chooses once; props and bindings follow the command.** My call on each, the user's to overrule. Styles: an app-wide "Styles Folder" setting, kept in the app's defaults, passed as `styles:`; with none set a scene gets the built-in look, and a scene naming a style that cannot be found says so [B08]. This stands in for the library, whose home is still the earlier brief's open question and is stage 7's. Props: `props/` beside the scene, the engine's default [F05]. Bindings: a scene that needs cells is opened leniently, as `liven check` opens it, so it draws with stand-in rects [F05], and File has "Choose Bindings…" to give the document a `.bind.json`, remembered for that file.

**[B10] Export is three menu commands, each with progress and cancel.** "Export Movie…" (ProRes 4444 with alpha), "Export Frames…" (a folder of PNGs with alpha) and "Export Frame…" (the frame on screen as one PNG), the formats the engine writes today and the earlier brief's [B12]. They run off the main thread under a sheet with a progress bar and a Cancel button. For that, `writeFrames` and `writeMovie` take an optional callback, called per frame with the count done and answering whether to go on [F03]; with none given they behave as now, so `liven` and `vids` are untouched. A cancelled export removes what it wrote.

**[B11] The app is built the way Phraso is.** `briefs/liven-brief.md`'s [B15], now due: an executable target `LivenApp` in `Package.swift` (a target `Liven` cannot sit beside `liven`); `Scripts/bundle-app.sh` after Phraso's, giving `Liven.app`, ad hoc signed, with `--debug` and `--out`; `App/Info.plist` and `App/AppIcon.icns`; and `Liven.xcodeproj` sharing that plist and icon [F07]. The icon is drawn by Liven from a scene kept in the repo, by a shell script after Phraso's `make-icon.sh` (`liven still`, `sips`, `iconutil`); no Python.

**[B12] The engine change is held to the frame gate, and the app is proven by running it.** The writers change [B10], so `./check-frames` prints `1149 frames, 0 differ` and `swift test` stays green, with a test that an export stopped by its callback stops and that one with no callback writes what it wrote before. The app's logic that needs no window (which frame a clock time shows, what a reload does to the playhead, what a changed file triggers) is tested as plain logic. The rest is checked by building `Liven.app` with the bundle script, opening `Examples/chirp.toml` in it, and seeing it play, scrub, redraw on an edit to the file, hold its picture over a broken edit, and export a movie the same length as `liven render --movie` gives.

---

## Open Questions {#open-questions}

- **Whether drawing needs to be made faster.** [F04] measured drawing with encoding, on one scene. If drawing alone is under the frame period, [B06] is enough; if a real scene plays visibly short of its rate, the answer is a cache of drawn frames around the playhead, and how large it may be is a memory question. Settled by timing `image(at:)` alone on `chirp` and the heaviest Short when the canvas first draws; it changes what is built behind the canvas, not what the window does.

---

## Non-goals {#non-goals}

- **Sound.** No audio playback, no waveform, no audio file named by a scene [B01].
- **Asking about `vhome`, or trimming the app for it.** Closed [B02].
- **Editing of any kind.** No dragging on the canvas, no inspector, no saving; the Keynote-style inspector of `briefs/liven-brief.md` [B14] is stage 5's [B03].
- **A timeline.** Rows, bars and draggable beats are stage 5's; this stage has a scrubber [B05].
- **The library, and a style or prop browser.** Stage 7's. The styles folder of [B09] is a setting, not a library.
- **Other export formats.** H.264, HEVC and GIF remain the earlier brief's open question; the viewer exports what the engine writes [B10].
- **SwiftUI, and Phraso's view code.** Phraso's build shape and document class are the model [B11]; its views are not copied.
- **Notarizing, a licence and a release.** "Distributed like Tug" is still `briefs/liven-brief.md`'s open question; the bundle is ad hoc signed [B11].
- **A command-line change.** `liven`'s verbs and arguments stay as they are.

---

## Exit {#exit}

**An arc**, in this repo alone. Its shape, as raw material: the writers' callback first, with its tests and the frame gate, since it is the one engine change [B10], [B12]; then the app target, the bundle script, the plist, the icon and the Xcode project, with a window that opens a scene and shows frame 0 [B04], [B11]; then the transport and clock-driven playback, with the timing of [F04] taken there [B05], [B06]; then watching and reload with the error bar [B07], [B08]; then the styles folder and bindings [B09]; then the three exports with their sheet [B10]; then the run of [B12]. `docs/liven.md` gains a section on the app, `CLAUDE.md`'s layout names `Sources/LivenApp/`, `Scripts/` and `App/`, and `briefs/overture-app-brief.md`'s status says stage 4 landed, that sound was withdrawn [B01] and that the `vhome` question is closed [B02].

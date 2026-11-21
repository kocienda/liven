<!-- brief-skeleton v1 -->

# Overture as a standalone Mac app

*The tool was renamed Liven on 2026-11-20, after this was written: read Liven for Overture and `/u/src/liven` for `/u/src/overture` throughout. `briefs/liven-brief.md` records the rename and carries the work on, and governs where the two differ.*

**Purpose:** Overture draws motion graphics from a scene file, but making one is slow: every coordinate is worked out by hand, nothing can be dragged, nothing is timed to sound, and a look or a prop cannot be reused. The user wants many more graphics, for the `vhome` video and for use elsewhere, and wants a real app to make them in.

*Written in the `vids` repo before the engine moved. Paths in the Evidence section (`Sources/OvertureKit/`, `videos/…`, `styles/overture/`) are `vids` paths as they stood at `d0c797a`; the engine's files are now under this repo's `Sources/OvertureKit/`, and the scenes and styles are still in `vids`. All seven stages have landed, and the prompt: see [Status](#status).*

---

## Purpose {#purpose}

The user, on 2026-11-20, after the `chirp` insert for `vhome` was made by hand-written scene file:

> I'm thinking of using overture to generate and insert *many* more motion graphics for many more places to turn my recorded audio into more voice-over time. I know that we just did work on overture in a recent commit where we shied away from making it a standalone app, with a custom user interface that will make it easier to see, build, make presets, etc. I think that maybe we should.

And on the first sketch, which proposed a second executable inside `vids`:

> this doesn't really sound like a standalone app. I think I want that. Some of these graphics will be used in other places.

> I want the whole app. In fact, I want: a feature where I can generate *single-frame stills* in addition to motion graphics; control over dimensions, backgrounds, graphical styles, etc.

So what is wanted is a standalone application for seeing, building, timing, styling and exporting Overture graphics, still and moving, whose output is not tied to the `vids` repo.

---

## Evidence {#evidence}

**[F01] The script wants far more graphics than it has cues for.** `videos/vhome/script/vhome.md` has 6 `insert` cues. Reading it for passages that carry a picture gives at least a dozen more: dev-fused versus prod-fused phones, the house full of furniture, the hotel room, the furniture being swapped (Obj-C for Swift), the list of features built at the telnet prompt, the tub of prototypes and the crusher, the Ai Pin's laser, the boxes that never arrived, the 2018 note typed out. The count of 15 to 20 scenes for the one video is an estimate from that reading, not a list the user has approved. **(cue count verified; scene count is an estimate)**

**[F02] One 7-second scene took 25 shapes and 245 lines, all placed by arithmetic.** `videos/vhome/chirp.toml` (commit `df182f3`, edited since) draws a MacBook, a cable, a phone and a terminal. Every `at` and `size` was computed by hand, checked by drawing a still with `vid scene still` and reading the PNG, and corrected. Four rounds of user feedback each needed an edit, a still, and a full re-render. **(verified)**

**[F03] A scene has no groups.** The phone is five shapes that each repeat the same `fly`, through a `[template.phone]`; a template shares keys, it does not make a rigid body. The terminal's window, page, three lines and cursor are placed in frame coordinates inside the laptop's screen rect, which the scene file's header comment records by hand ("its screen is x 242 to 878, y 246 to 638"). Moving or resizing the laptop leaves all of them wrong. **(verified, `videos/vhome/chirp.toml`; `Sources/OvertureKit/Scene.swift` reads `[[shape]]` and `[template.*]` only)**

**[F04] A scene has no repeat and no type-on.** The acts are `fly`, `appear`, `move`, `tuck`, `exit` (`docs/overture.md`, "The acts, in order"). The blinking cursor was made from four rects in one place, each appearing and then removed by a 0.04 s `move` with `gone = true`. Terminal lines appear whole; none can arrive a character at a time. **(verified)**

**[F05] Nothing in Overture knows about sound.** A scene's times are numbers and named `[beats]`. There is no audio in the engine or the command, so a beat is matched to a narrated word only later, in Final Cut. **(verified, `Sources/OvertureKit/`)**

**[F06] The loop is edit, render every frame, open the movie elsewhere.** `vid scene render … --movie` wrote 208 frames for `chirp`; there is no preview that plays a scene, and nothing redraws when the file changes. **(verified)**

**[F07] The engine is already a library with a narrow surface.** `Sources/OvertureKit/` is about 1,700 lines: `loadDrawing(scene:style:styles:bindings:lenient:)` returns a `Drawing`, which gives `image(at:panels:)`, `until`, `frames`, `summary`; `writeFrames` and `writeMovie` are the outputs (`Drawing.swift`, `Output.swift`). A style is `Style` (`ground`, `palette`, `shadow`, `motion`, `font`), loaded from `styles/overture/<name>.toml` and overridden key by key under a scene's `[style]`. A scene sets `size` and `fps`. **(verified)**

**[F08] Its ties to `vids` are few.** `OvertureKit` imports `VidsKit` in two files, `Style.swift` and `Drawing.swift`, and the only symbol it takes is `TOML.parse`. Three places in `vids` use `OvertureKit`: `Sources/ComposeKit/Short.swift` (a Short's overture, with bindings from the recording), `Sources/vid/SceneCommand.swift` and `Sources/vid/Vid.swift`. **(verified by grep)**

**[F09] Part of the shape vocabulary is Tug's.** `ShapeKinds.all` in `Sources/OvertureKit/Shapes/Shape.swift` lists eleven kinds. `mark` is Tug's session dot, `pill` takes the glyphs `session` and `commit`, and `crop` cuts a live piece of a Tug capture through `Bindings`. The other eight (`page`, `window`, `laptop`, `rect`, `disc`, `symbol`, `text`, `picture`) are general. A new kind is one type and one line in that list, as `laptop` was (`Shapes/Laptop.swift`). **(verified)**

**[F10] The posted Shorts are a fixed reference.** `docs/overture.md`, "Checking a change to the library": the five Shorts' scenes were checked against the scripts they replaced on 2026-11-19, 1,069 frames, byte for byte the same. Scenes live at `videos/<slug>/overture.toml` for `short-atoms`, `short-git`, `short-language`, `short-layout`, `short-status`; `short-layout` uses the `pile` choreography rather than shapes and acts. **(verified from the doc and the tree; the frame comparison was not re-run for this brief)**

**[F11] Scene files carry their intent in comments.** Every scene opens with a prose header saying what the graphic is and why it is paced as it is, and shapes carry trailing comments (`# the chrome ring`). `TOML.parse` returns values only, so anything that reads and rewrites a scene through it loses all of that. **(verified, `videos/short-status/overture.toml`, `videos/vhome/chirp.toml`)**

**[F12] Stills exist only as a command-line extraction.** `vid scene still <scene> --out <png> --at <t>` draws one moment, and `--panel t,scale,from,to` composes several moments on one ground for a poster. A scene with `pattern = "none"` in its ground draws with transparency. There is no notion of a document that is a still, nor of named moments. **(verified, `docs/overture.md`, "Stills and posters")**

**[F13] Captions took the same road earlier.** The word-highlighted captions work moved out of `vids` into its own repo at `/u/src/phraso`, a Swift package with a command and an app, and a brief for porting that app to AppKit is in `/Users/kocienda/briefs/phraso-appkit-port-brief.md`. I have not read Phraso's code for this brief; it is a precedent for the move, not a verified template for the layout. **(repo and brief exist: verified; their contents: not read)**

---

## Decisions {#decisions}

**[B01] Overture becomes a standalone Mac app in its own repository.** The user's call, made against a proposal to keep it as a second executable in `vids`: "Some of these graphics will be used in other places." The repo holds the engine (`OvertureKit`, moved out of `vids`), the app, and a command-line tool for scripted renders. The location `/u/src/overture` is my suggestion, beside Phraso [F13], and is the user's to change.

**[B02] The interface is AppKit, with no SwiftUI anywhere.** The user: "AppKit. Definitely." This matches the rule already in `CLAUDE.md` for the engine's drawing (2026-11-19). The canvas and the timeline are custom-drawn views in either framework, so nothing is lost.

**[B03] `vids` consumes `OvertureKit` as a package dependency after the move.** `vid short`, `vid scene` and `vid overture` keep working [F08]. `OvertureKit` takes its own TOML reader with it, since `TOML.parse` is the one thing it borrows [F08]. This adds a second dependency to a package whose `CLAUDE.md` says "the one fetched dependency is swift-argument-parser"; that sentence is corrected in the same change.

**[B04] The posted Shorts' frames do not move.** The byte-for-byte comparison of [F10] gates the engine's move and every engine change after it that is not meant to alter a posted Short. Render before and after to two folders and `cmp`.

**[B05] The Tug shapes stay in Overture, as a pack.** `mark`, `pill`'s glyphs and `crop` [F09] remain kinds the app can draw, so it can open the Shorts' scenes. The argument: the app is the user's, Tug is the user's, and a scene the app cannot open is worse than a few product-specific shapes in the list. Revisit if Overture is ever distributed to others. *Revisited on 2026-11-21: the Tug shapes, the `tug` look's styles and `pile` become the Tug preset, which the app installs into the library on request and offers `pill`, `mark` and `wave` only while it is installed; the engine still draws every kind, so the Shorts' scenes open as before (`briefs/liven-tug-preset-brief.md`, [B01]–[B04]).*

**[B06] A scene remains a text file that a person, the app and a model can all write.** The app is a second way into the same files, not a replacement format. `chirp` was made from one sentence of the user's by writing a file [F02], and the app must not remove that path.

**[B07] The engine grows first, because the app can only edit what a scene can say.** Four additions, each answering a measured gap:
- **Groups**: a body with its own pose and acts, whose children are placed in its space [F03].
- **Props**: a saved group with parameters, used by name, kept in a library. This is the "preset" the user asked for.
- **Repeat and type-on**: a blink act, and text arriving a character at a time [F04].
- **Anchors**: a shape placed by a named part of another ("the laptop's screen") instead of numbers [F03].

`videos/vhome/chirp.toml` rewritten on these is the acceptance test; I expect it to shrink by more than half, which is a prediction, not a measurement.

**[B08] The whole app is in scope, not only a viewer.** The user: "I want the whole app." One window per document, with four parts:
- **Canvas**: the frame at the playhead; select, drag, size and tilt handles, snapping to shapes and anchors.
- **Timeline**: a row per shape or group, a bar per act, draggable beats, the narration's waveform, live playback with sound [F05], [F06].
- **Inspector**: the selection's fields; with nothing selected, the document's settings.
- **Library**: props, styles and scene templates; drag one in, save the selection as a prop.

**[B09] Stills are first-class.** The user asked for single-frame stills beside motion. A document with no acts is a still and shows no timeline; any moment of a motion scene can be marked as a named frame; either exports as PNG at 1×, 2× or a set size, with its background or with transparency. This builds on what `vid scene still` already draws [F12].

**[B10] Dimensions, background and style are document settings the user controls in the app.** The user asked for "control over dimensions, backgrounds, graphical styles, etc."
- **Dimensions**: presets (1920 × 1080, 1080 × 1920, 4K, square) or any custom size, and the frame rate. A scene already carries `size` and `fps` [F07].
- **Background**: the style's ground, a solid, a gradient, a pattern, a picture, or transparent.
- **Style**: choose one and the scene redraws in it; edit palette, shadow, motion timings and type face; save the result as a new style. The `Style` type already separates these [F07].

**[B11] A document carries what it needs to draw.** Size, frame rate, background and style are in the file; a prop or style it uses is named from the library or embedded. The argument is [B01]: a graphic used elsewhere must not depend on a folder in `vids`.

**[B12] Export is PNG for stills and ProRes 4444 with alpha for motion, with a batch export for a folder of scenes.** Those are the two formats the engine writes today [F07], and batch export is what [F01] needs. Other formats are an open question below.

---

## Open Questions {#open-questions}

- **How the app edits a scene file without destroying it.** *Answered on 2026-11-20 and built as stage 3 ([Status](#status)); what follows is the question as it stood.* The user called this "machinery that we need to work out", and their sentence on it was cut off ("We need"), so what follows is my proposal, not a decision. Proposed: a lossless reader and writer that keeps every comment, blank line and ordering, changes only the value an edit touches, and appends a new shape in a standard layout, with "open and save an untouched file gives back the same bytes" as its test [F11]; a comment above a shape belongs to that shape and is shown as its note; every gesture saves, and the app reloads when the file changes on disk, so the app and a model can alternate on one file. What would settle it: the user finishing the sentence, and a decision on what happens when the file changes on disk mid-gesture.

- **Which other export formats.** *Answered on 2026-11-21: H.264 MP4 and HEVC with alpha, no GIF (`briefs/liven-library-brief.md`, [B15]); what follows is the question as it stood.* "Other places" may mean the web or slides, where H.264 or HEVC movies and perhaps GIF matter. Settled by the user saying where the graphics are going.

- **Whether `vhome` waits for the app.** *Closed on 2026-11-20: it waits for the whole app ([Status](#status)).* The engine move, the engine additions and a viewer with audio would be enough to make its inserts quickly with a model writing the scenes; editing, settings and the library could follow after the video ships. This is a scheduling call that is the user's.

- **Where the library lives.** *Answered on 2026-11-21: a folder the user chooses (`briefs/liven-library-brief.md`, [B01]); what follows is the question as it stood.* Props and styles could sit in the app's Application Support folder, in a folder the user chooses, or in each project's repo (as `styles/overture/` does in `vids` now). [B11] makes documents portable either way; the question is where the shared originals are kept and whether they are under version control.

- **What `pile` becomes.** *Answered on 2026-11-21: it stays a choreography in code, its times edited on the timeline, a row per window and its `snap`, `until` and fade as markers, and it comes with the Tug preset (`briefs/liven-tug-preset-brief.md`, [B06], [B07]); what follows is the question as it stood.* `short-layout`'s overture is a choreography in code, not shapes and acts [F10]. The app can play it, but whether it can edit it, or shows it read-only, is undecided.

---

## Non-goals {#non-goals}

- **A second executable inside `vids`.** Proposed in the first sketch and rejected by the user as not a standalone app [B01].
- **SwiftUI, in any part.** Rejected outright [B02].
- **A viewer only.** Proposed as a possible stopping point and rejected: the user wants direct manipulation, settings, stills and the library [B08].
- **An app-owned binary or opaque document format.** Rejected by [B06]: the file stays text that can be written without the app.
- **Retrofitting the posted Shorts.** Their scenes must still open and draw identically [B04], but they are not rewritten onto groups or props unless the user names one.
- **Replacing Motion or the Final Cut templates.** `Sources/MotionKit/` and `templates/` in `vids` are a separate system and are not touched.
- **Captions.** They live in Phraso [F13].

---

## Exit {#exit}

**An arc.** The work has a natural order, each stage useful before the next:

1. Move `OvertureKit` to its own repo with its own TOML reader; `vids` takes it as a dependency; the Shorts' frames compare equal [B03], [B04]. **Done** ([Status](#status)).
2. Engine additions: groups, props, blink, type-on, anchors; `chirp.toml` rewritten on them [B07]. **Done** ([Status](#status)).
3. The file machinery: a lossless reader and writer for scene files. **Done** ([Status](#status)).
4. The app as a viewer: open, play, scrub, reload on change, export [B08], [B12]. **Done** ([Status](#status)); without sound.
5. Editing: canvas, timeline and inspector, written back to the file [B08]. **Done** ([Status](#status)).
6. Document settings, the style editor and stills [B09], [B10]. **Done** ([Status](#status)).
7. The library and batch export [B08], [B11], [B12]. **Done** ([Status](#status)).

Stage 1 wrote into a new repository and changed `vids`' package manifest, so it spanned two checkouts; stages 2 onward are in this repo alone. The first open question should be answered before stage 3 is begun.

---

## Settled at the arc's door (2026-11-20) {#door}

**[B13] The first arc was stage 1 only.** The user's choice when the arc was opened: the move of `OvertureKit` to its own repository, `vids` consuming it, and the Shorts' frames comparing equal [B03], [B04]. Stages 2 to 7 live wholly in the new repo and are arcs opened from here. Nothing in [B07] to [B12] was built in it, and no open question above needed an answer for it.

**[B14] The new repo is `/u/src/overture`, and `vids` takes it as a local path dependency.** It has no remote, so a URL dependency is not available. `vids`' `Package.swift` reads the path from `OVERTURE_REPO`, else `/u/src/overture`, the way the Tug checkout is found by `TUG_REPO`; the path is absolute because an arc's worktree does not sit beside `src/`. The `./vid` launcher's newer-than check also looks at this repo's `Package.swift` and `Sources/`, so an engine edit rebuilds `vid`.

**[B15] The new repo was initialised and left uncommitted.** `git init` and the files, no commit, no remote, no push: commits are the user's, there as here.

**[B16] `TOML.swift` is copied, not moved.** `VidsKit`'s reader stays, because `PipelineKit` and `CaptionsKit` use it; `OvertureKit` has its own copy inside its module, internal, and the TOML tests came with it. `OvertureKit` imports nothing from `vids`.

**[B17] The scene command went with the engine and `vid scene` stays.** This repo has its own command (`overture render|still|check|shapes`, the same arguments `vid scene` takes) so it can be used without `vids`; `vid scene`, `vid overture` and `vid short` keep working over the package [B03]. `docs/overture.md` moved here with the engine, and `vids`' `CLAUDE.md` points at it. `styles/overture/` and every scene file stay in `vids`: where the shared library lives is an open question above.

---

## Status {#status}

**Stage 1 landed on 2026-11-20**, joined onto `vids`' `main` as `fad989c`. What it left:

- **This repo** holds the engine (`Sources/OvertureKit/`, identical to `vids`' copy at `d0c797a` but for the two `import VidsKit` lines), its own TOML reader, the `overture` command, `Tests/OvertureKitTests/` (10 tests), `Examples/hello.toml`, `docs/overture.md` and `CLAUDE.md`.
- **`vids`** has no `Sources/OvertureKit/` and builds against this package. Its `Package.swift` looks the product up under the name SwiftPM gives this repo's folder, so `OVERTURE_REPO` may point at a worktree of this repo with any folder name.
- **The frames:** the six Shorts' overtures (`short-atoms`, `short-git`, `short-language`, `short-layout`, `short-status`, `short-shell`) and `vhome`'s `chirp`, 1,149 frames, compared equal before and after the move, and this repo's own `overture render` drew `short-git` and `chirp` the same. The inputs and `render.sh` are in `~/Library/Caches/vids/overture-baseline/`, and `docs/overture.md`, "Checking a change to the library", has the recipe; it is the gate [B04] sets on every stage after this one.

**Stage 2 landed on 2026-11-20**, under the tool's new name, Liven (`briefs/liven-brief.md`). A scene can say a group (`[group.<name>]` and `in`), an anchor (`id`, `on`, `fit`), `blink`, `type` and a prop (a file of shapes with `[params]`, used with `prop` and `with`); `docs/liven.md` is the reference for each. `Examples/chirp.toml` with `Examples/props/phone.toml` is `chirp` restated on them, 164 and 89 lines against the original's 245, and a test holds it to the original's frames outside the terminal's page. The Shorts' 1,149 frames are unmoved (`./check-frames`). Not done, and `vids`' to do: replacing `videos/vhome/chirp.toml` there with the rewrite, and a `--props` option on `vid scene` (a scene in `vids` finds props in `props/` beside it without one).

**Stage 3 landed on 2026-11-20**, the file machinery. The user finished the open question's sentence when the arc was opened: a lossless reader and writer for scene files, so the app can edit one without losing comments, blank lines or ordering. `SceneFile` in `LivenKit` reads a scene, style or prop file, answers any value at an address (`shape[3].fly.land`), sets, removes and inserts values, appends, deletes and moves shapes, reads and sets a shape's note (the comments directly above it and its header's own), and saves only over the bytes it read or last wrote. An untouched file is written back byte for byte, and an edit changes only the characters it touches. The engine reads every file through it, so there is one grammar; the old reader is gone, and its values for the thirteen real files and its error messages are held as test fixtures. The Shorts' 1,149 frames are unmoved (`./check-frames`). `docs/liven.md`, "What an edit keeps", says what the app may change in a file. What the app does when the file changes on disk mid-gesture is stage 5's; the recommendation recorded for it, the user's to overrule, is that between gestures the app reloads, and a gesture that ends on a file that changed beneath it is applied to the new file if its address still resolves there and dropped with a notice if not.

**Stage 4 landed on 2026-11-20**, the app as a viewer. `Liven.app` (`Sources/LivenApp/`, built by `Scripts/bundle-app.sh` or `Liven.xcodeproj`) opens a scene file and plays, scrubs and steps it by the clock, with a frame cache so a heavy scene plays smoothly once drawn; it watches the scene and every file it was drawn from and redraws on a change, holding the last picture under a bar with the engine's message when the change does not read; it takes styles from one folder the user chooses and bindings chosen per scene; and it exports a movie, the frames or one frame, with progress and a Cancel that leaves nothing behind. Its exports equal what `liven` writes for the same scene. The writers gained a progress callback for it, and the Shorts' 1,149 frames are unmoved (`./check-frames`). Two decisions were made when the stage was opened (`.tug/arcs/liven-viewer/brief.md`): **sound is withdrawn**, from the viewer and from Liven as a whole, so the timeline's waveform and "live playback with sound" above are gone too, and a scene's times stay numbers and named beats; and **`vhome` waits for the whole app**, which closes the scheduling question below. `docs/liven.md`, "The app", is how it is used.

**Stage 5's first arc, the canvas, landed on 2026-11-20** (`briefs/liven-editing-brief.md`, which splits editing into three arcs: the canvas, then the inspector, then the timeline). `Liven.app` now edits the file it opens. File ▸ New makes a scene at a size from a table of the standard video sizes and their half widths, and Format ▸ Canvas Size changes it. On the canvas a click selects as Keynote does (the outermost group, a double-click to go in, a prop's use as one thing), and a selection is moved, sized with eight handles and tilted with a knob, snapping to the frame and to other things with guides; the arrows nudge it, and Delete, Duplicate and Arrange take shapes. Each gesture writes the one key that holds what was dragged, in its own terms (`at`, `corner`, `size`, `tilt`, a `move`'s `to`, a group's `scale` or `fit`, an offset `on` a part), and is one edit saved at once through `SceneFile`, so the file is always what the canvas shows and a drag changes one value with every comment in place. A file changed on disk under a gesture is not overwritten: the gesture is applied to the new file if its addresses still resolve and dropped with a notice if not. Undo goes back a gesture at a time to the file's bytes. The engine gained `SceneLayout`, where each shape and group stands at a time, by address, and the Shorts' 1,149 frames are unmoved (`./check-frames`). `docs/liven.md`, "The app", is how it is used.

**The prompt landed on 2026-11-20**, an arc of its own between stage 5's canvas and its inspector (`.tug/arcs/liven-prompt/brief.md`). Each document window has a prompt under its transport: a sentence sent to an AI that changes the scene file itself, with the playhead's time, the selected addresses and one picture of the canvas at the playhead going with it, progress shown as it arrives, Stop, and the whole prompt one undo step back to the file's bytes. Two connections reach the AI, chosen in a new Settings window (⌘,, General and AI panes): Claude Code, the `claude` command signed in on the Mac, run in the scene's folder able only to read and edit files and run the `liven` the app now carries; and the Anthropic API, with its key in the Keychain alone, a streamed request, two scene tools whose changes are checked by the engine before they are saved, and a limit of 16 rounds. The app's bundle carries `docs/liven.md` and `liven` for both. Proven live through Claude Code on a copy of `Examples/hello.toml`: a prompt added a shape, seen on the canvas, appended with every comment in place, and undone to the original bytes. No API key was set, so no live request was made through the API; its tests run on streams written by hand in the documented shape. `docs/liven.md`, "The app", is how it is used.

**Stage 5's second arc, the inspector, landed on 2026-11-20** (`briefs/liven-inspector-brief.md`). Each document window has an inspector 270 points wide down its right side, hidden and shown with View ▸ Hide Inspector (⌥⌘I). With nothing selected it shows the document: canvas size, frame rate, `end` and the style. With one shape it shows the kind's own fields from one table checked against the engine's list of kinds, a colour as a pop-up of the style's roles, then Position, Size and Rotate, which write the key a drag would, then the thing's acts as rows that open to their keys, with Add Act, and its note, the comment above its table. A group shows its name, Arrange, acts and note; a prop's use shows the params its prop declares; several things show the fields and numbers they share, "Multiple" where they differ, set on every one as one edit. The Insert menu, and a pull-down at the inspector's head, add a shape of any kind at the frame's centre, writing `end` where the scene has none. Every field is one edit through the path a gesture uses, so it changes one value with every comment in place and undoes to the file's bytes. `SceneFile` gained `wrap`, which makes a lone inline table a list so a second `move` can be added, and the Shorts' 1,149 frames are unmoved (`./check-frames`). `docs/liven.md`, "The app", is how it is used.

**Stage 5's third arc, the timeline, landed on 2026-11-20** (`briefs/liven-timeline-brief.md`), and with it stage 5. The transport's place under the canvas is now a timeline: a strip with play, the time, loop and zoom; a ruler of seconds with the beats and the end as markers; and a row for each shape, group and prop's use the file writes, in file order with groups opening over their children, each with a bar for each act and a strip for `blink` and `type`. Its height drags and View ▸ Hide Timeline (⌥⌘T) folds it to the strip and ruler. Selection is shared with the canvas, and a clicked bar opens its act in the inspector. Dragging a bar moves its act in the terms its time is written in, a beat's offset staying an offset; dragging its end writes the key that sets its length; both snap to the scene's other times. A beat's marker drags, a double-click adds or renames one, and a rename takes every time naming it along; the end drags where the file says `end`. Delete and the arrows act on a selected act or beat and never on its shape; a template's act is hatched and refused. Each is one edit through the path the canvas uses, so it changes one value with every comment in place and undoes to the file's bytes. The engine gained `SceneSchedule`, the read-only schedule the timeline is drawn from, and `SceneFile` gained `rename` and starts a table a key is set in; the Shorts' 1,149 frames are unmoved (`./check-frames`). `docs/liven.md`, "The app", is how it is used.

**Stage 6 landed on 2026-11-20**, styles and stills (`briefs/liven-styles-stills-brief.md`). The Document pane's Style row is a pop-up of the styles folder's styles, and with nothing selected the inspector has a second tab, Style, that edits the ground, palette, shadow, motion and type by writing the scene's own `[style]` overrides, never the style file, with Revert to Style and Save as New Style…, which writes the look as a new style file and points the scene at it with the same frames; a style saved outside the styles folder is named by a path the engine reads from the scene's folder. A scene in which nothing has an act is a still: it needs no `end`, and its window has no timeline until an edit gives it an act. A scene names moments in `[stills]`, which the timeline shows as markers made and changed as beats are and the Document tab lists. Export Frame… gained a size (1×, 2×, or a set width or height) and the choice of the ground, File ▸ Export Stills… writes every still into a folder, and `liven still` gained `--still`, `--scale`, `--width`, `--height` and `--no-ground`, so the command writes the file the app does, which a test holds byte for byte. Each change is one edit through the path the canvas uses. The Shorts' 1,149 frames are unmoved (`./check-frames`). `docs/liven.md` says each thing in "A style", "A scene", "The app" and "Stills and posters".

**Stage 7 landed on 2026-11-21**, the library and batch export (`briefs/liven-library-brief.md`), and with it the plan. A library is one folder the user chooses, holding `styles/`, `props/` and `templates/`; File ▸ Choose Library Folder… and the Settings window's General pane set it, `--library` names it to the command, and a styles folder chosen before it keeps working until a library is. A panel down each window's left side (View ▸ Show Library, ⌥⌘L) lists the scene's own props and the library's props, styles and templates, each as a picture the engine draws. A prop is content: dragged onto the canvas, or chosen from Insert ▸ Prop, it is copied to `props/` beside the scene with its pictures and used there, so the scene draws anywhere, and the scene's copy and the library's original change only when asked (Add to Library, Update from Library). A style is named, by a drop or the pop-up, and Embed Style writes the whole look into the scene. A template is a scene in `templates/`: New from Template… copies one out with its props, Save as Template… copies the open scene in. Arrange ▸ Save Selection as Prop… writes the selected shapes or group as a prop and leaves one use where they stood, with the same frames, which a test holds. A prop opens as a document in a window of its own, drawn in the scene it was opened from or alone, edited with the same canvas, inspector and timeline in the prop's own space, with a Params pane and a `$` value bound and released from its field. Movies gained two formats beside ProRes 4444, H.264 in an `.mp4` and HEVC with alpha in a `.mov` (`--codec`, and Format in Export Movie…'s panel), and File ▸ Export Folder… and `liven export` write every scene of a folder as a movie, frames or stills through one walk in the engine, `FolderExport`, the app's result held to the command's by a test. The engine also reads a prop's picture from the prop's folder and draws a prop standing alone (`loadDrawing(prop:)`). Every change to a scene or a prop is one edit through the path the canvas uses, and the Shorts' 1,149 frames are unmoved (`./check-frames`). `docs/liven.md` says each thing at its head, in "Props" and in "The app".

**Nothing of the plan is left.** `vhome`, which waited for the whole app, is next, and it is `vids`' work; so are the two things stage 2 left there, replacing `videos/vhome/chirp.toml` with the rewrite and a `--props` option on `vid scene`.

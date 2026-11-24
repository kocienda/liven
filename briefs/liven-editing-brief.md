<!-- brief-skeleton v1 -->

# Editing: the app changes a scene on its canvas, in its inspector and on its timeline

**Purpose:** Liven.app shows a scene and cannot change it, so every position, size and time is still worked out by hand in a text file. The user wants to make graphics in the app, starting from a canvas at a standard video size or half of one.

---

## Purpose {#purpose}

This is stage 5 of `briefs/overture-app-brief.md`: "Editing: canvas, timeline and inspector, written back to the file." Stage 4, the viewer, is on `main` as `7e31b85`; stage 3 gave the app `SceneFile`, which changes a file without touching what an edit did not name.

The user, on 2026-11-20, asked to brief this stage and added one thing to it:

> For canvas, I want a number of standard video format sizes, including half-widths for these standard sizes so I can make a video that can easily be paired 2-up with other content.

So what is wanted is the editing app: select what is on the canvas and move, size and tilt it; change the selection's fields in an inspector; move acts and beats on a timeline; all of it written back to the scene file; and a canvas whose size is chosen from standard video sizes and their half-widths. Earlier in the same conversation the user settled that Liven has no sound and that `vhome` waits for the whole app (`briefs/liven-viewer-brief.md`, [B01] and [B02]); both hold here. Where this brief differs from the three before it, this one is later and governs.

---

## Evidence {#evidence}

**[F01] The app reads and never writes.** `Sources/LivenApp/Document.swift` holds a `LoadedScene` (the `SceneFile` beside the `Drawing`), sets `autosavesInPlace` false, and throws "Liven does not save scenes" from `data(ofType:)`. It watches the scene and every file the drawing was made from and reloads on a change. The app is 912 lines in seven files, with its window-free logic in `Sources/LivenAppCore/` (`Playback.swift`, `SceneLoad.swift`, `Watching.swift`) under `Tests/LivenAppTests/`. **(verified)**

**[F02] The canvas only shows a picture, and the arrow keys are taken.** `CanvasView.swift` is 53 lines that draw a `CGImage` fitted to the view. The viewer's transport gives the left and right arrows to stepping one frame (`briefs/liven-viewer-brief.md`, [B05]). **(verified by file size and the viewer's brief; `CanvasView.swift` and the key handling were not read line by line)**

**[F03] The engine does not say where anything is.** `Scene` (`Sources/LivenKit/Scene.swift`) is public, but its `actors`, `groups`, `Actor`, `Pose` and `pose(_:_:)` are internal. An `Actor` carries a `name`, a rest pose (`x`, `y`, `w`, `h`, `tilt`), its acts and its group, and nothing that says which `[[shape]]` of the file it was made from. `Drawing` gives an image for a time and no geometry. So the app cannot hit-test a click or tell which entry of the file a drawn shape is. **(verified)**

**[F04] A shape's place is written several ways.** `at = [x, y]` is the center at rest, or `corner = [left, top]`; `size` is two numbers or one; `tilt` is degrees. A shape with `like` takes keys from a `[template.<name>]`. A shape `in` a group has `at` in the group's space, and a group has its own `at`, `tilt` and `scale`. A shape or group with `on = "<id>.<part>"` has `at` as an offset from that part. A `move` may carry `to`, `size` and `scale`, after which the shape stands somewhere other than its rest pose. A prop's use is one `[[shape]]` entry with `prop`, expanded into a group and its children. `Pile`, `short-layout`'s choreography, is code, not shapes. **(verified, `docs/liven.md`, `Scene.swift`)**

**[F05] A scene's size is one key with a default.** `size = [w, h]`, default `[1080, 1920]` (`Drawing.swift`, `docs/liven.md`); positions are frame pixels and are not scaled when `size` changes. Bindings' rects are stated as frame pixels from the top left (`Canvas.swift`). **(verified; that a shape's `at` is measured from the top left is read from the examples and the bindings' comment, not from the drawing code)**

**[F06] `SceneFile` has the edits this stage needs.** Set a value or add a missing key at an address (`shape[3].at`, `shape[0].move[1].to`, `beats.plug`, `group.cable.at`), remove a key or element, insert an array element, append, delete and move a `[[shape]]`, read and set a shape's note, and a save that writes only over the bytes it read or last wrote and otherwise throws `ChangedOnDisk` with what is there (`Sources/LivenKit/SceneFile.swift`). A value set to what it already is changes nothing. It has no "insert a `[[shape]]` at place n": a new entry goes after the last. **(verified)**

**[F07] The inspector's measurements exist in Phraso.** `/u/src/phraso/Sources/PhrasoApp/StyleViews.swift`, `enum Pane`: a 270 pt pane, 16 pt margins, 238 pt of content, 24 pt control rows 9 apart, 50 pt value fields, 65 pt for X, Y and Angle, a 3 pt gap to a stepper, a 151 pt slider beside a field and stepper, 13 pt labels and semibold titles, 11 pt captions. **(verified)**

**[F08] The shape vocabulary is listed by the engine.** `ShapeKinds.all` gives each kind's name, a summary and its keys, which `liven shapes` prints. Which keys a kind requires, and what a sensible new one looks like, is not recorded anywhere. **(verified, `Sources/liven/main.swift`; the absence by reading `Shape.swift`'s size and the command's output shape, not exhaustively)**

---

## Decisions {#decisions}

**[B01] Stage 5 is three arcs, in this order: the canvas, the inspector, the timeline.** The canvas arc is the smallest loop that proves gesture to file to redraw, and it carries everything the other two rest on: selection, the engine's account of where things are, writing back, and undo. Each arc leaves an app that is useful as it stands. The viewer was about 900 lines; this stage is several times that, and one arc of it would be read cold by its audit as one diff.

**[B02] The canvas offers standard video sizes and the half-width of each.** The user's words above. The list, mine and the user's to change: 4K UHD 3840×2160, HD 1920×1080, 720p 1280×720, vertical 4K 2160×3840, vertical HD 1080×1920, square 1080×1080; beside each its half-width, 1920×2160, 960×1080, 640×720, 1080×3840, 540×1920, 540×1080; and Custom, any width and height. The list is one table in `LivenAppCore`, shown with its name and pixels ("HD, half width · 960 × 1080"). Two halves stand side by side in the full size with nothing to trim, which is what "2-up" asks for.

**[B03] A size is chosen for a new scene and can be changed on an open one.** File ▸ New asks for a size from [B02] and a place to save, and writes a scene with `size`, `fps = 30` and nothing else, since the app edits files and an untitled document has none. Format ▸ Canvas Size, with the same list, sets `size` on the open scene, adding the key where the file relied on the default [F05]. Shapes are not moved or scaled by it: positions are frame pixels, and re-laying-out a scene for a new frame is a choice the app cannot make for its author. When the inspector lands, its document pane shows the same list.

**[B04] The engine says where things are, by address.** `LivenKit` gains a public, read-only layout of a scene at a time: for each shape and group, its address in the file (`shape[7]`, `group.cable`), its outline in frame pixels (center, size, tilt, through its groups), whether it is drawn at that time, the group or prop use it belongs to, and which key holds the place it stands in now: its rest pose, the `to` of a named `move`, or none because it is in motion [F03], [F04]. Hit-testing, selection outlines and snapping are computed by the app from this. It changes no drawing code, and `./check-frames` proves that.

**[B05] Selection works as Keynote's does.** A click selects the topmost thing under it; for a shape in a group, the outermost group; a double-click goes one level in. Shift-click adds to the selection, a drag on empty canvas selects by rectangle, Escape steps out a level and then clears. A prop's use selects as one thing and cannot be entered, since its children are the prop file's [F04]. A `Pile` choreography is shown and nothing in it selects [F04]. The selection is a set of addresses, re-resolved after every reload and dropped where an address no longer resolves.

**[B06] The canvas moves, sizes and tilts the selection with handles, and snaps.** Drag to move; eight handles to size, the corners keeping the aspect with Shift; a handle off the top edge to tilt, in whole degrees, with Shift for steps of 15. A drag snaps to the frame's center lines and edges and to other things' centers and edges, drawing a guide where it does; Command suspends snapping. With a selection the arrow keys nudge it one pixel, ten with Shift; with none they step frames as now [F02]. Delete removes the selected shapes with their notes, Command-D duplicates them as the last shapes of the file [F06], and Arrange ▸ Bring Forward, Send Backward, Bring to Front and Send to Back move a `[[shape]]` in the file, which is the draw order.

**[B07] A gesture changes the key that holds what was dragged, in that key's own terms.** At rest, a move writes `at`, or `corner` where the shape is placed by one; a resize writes `size` in the form the shape has (one number or two) and `at` where the center moved; a tilt writes `tilt`. A shape that stands at the end of a `move` at the playhead writes that move's `to`, `size` or `tilt` instead [B04]. A child of a group is written in the group's space, and a thing placed `on` a part as its offset [F04]. A key that came from a template is written on the shape, never on the template (`briefs/overture-app-brief.md`'s file-machinery non-goal, and the stage 3 brief). A thing in motion at the playhead can be selected and not dragged, and the canvas says so. Numbers are written whole.

**[B08] Every gesture ends in one edit and one save.** On mouse-up, or after a nudge, the app makes the `SceneFile` edits and saves at once; there is no unsaved state, no dirty dot and no Save command, so the file an editor or a model sees is always what the canvas shows. During a drag the canvas draws the picture from the edited text without saving. The watcher's reload after the app's own save changes nothing on screen. This is the earlier brief's "every gesture saves", now decided.

**[B09] A file that changed under a gesture is not overwritten.** Between gestures the app reloads [F01]. A save refused with `ChangedOnDisk` [F06] reloads the file and applies the gesture again if its addresses still resolve there, and otherwise drops it with a notice in the window's bar. This is the recommendation the stage 3 brief recorded for the user to overrule; it stands unless they do.

**[B10] Undo is the app's, one step per gesture.** `NSUndoManager`, per document. An undo restores the text the gesture changed, by the same guarded save; if the file was changed by anyone else since, the undo stack is cleared, since its steps describe a file that no longer exists.

**[B11] The inspector is Keynote's, on Phraso's measurements, and it is where a shape is added.** A 270 pt pane at the window's right, built in AppKit from the numbers of [F07]. With a selection it shows that thing's fields: place, size and tilt, its kind's own keys [F08], its note, and its acts as rows that open; with several, the fields they share. With nothing selected it shows the document: canvas size [B02], frame rate, end, and the style by name. A field writes through the same edit, save and undo as a gesture [B08], [B10]. Insert, a menu of the kinds in `ShapeKinds.all`, appends a shape at the frame's center with that kind's starting keys, which this arc writes down per kind [F08], and selects it. It belongs here because a new shape is nothing until its fields are set.

**[B12] The timeline is a row per shape or group and a bar per act.** Under the canvas, in place of the plain scrubber: the playhead across all rows, each act (`fly`, `appear`, `move`, `tuck`, `exit`, `blink`, `type`) a bar from its start to its end, and the `[beats]` as markers on a ruler. Dragging a beat writes its value and moves every act timed to it; dragging a bar whose time is a number writes the number, and one timed to a beat changes its offset; dragging a bar's end writes its duration. No waveform and no audio. Selection is shared with the canvas and the inspector.

**[B13] Each arc is proven the same way.** The engine's layout [B04] has tests over the examples and holds the frame gate at `1149 frames, 0 differ`. What a gesture writes [B07], the size table [B02], snapping and the re-apply rule [B09] are plain logic in `LivenAppCore`, tested without a window, each against the text of a real example before and after. The app is then built with `Scripts/bundle-app.sh` and driven: a new scene at a half-width size; a shape in `Examples/chirp.toml` dragged, with the file's diff showing one changed value and every comment in place; an undo that gives the original bytes back; an edit made in a text editor while the app is open appearing on the canvas.

---

## Open Questions {#open-questions}

- **Whether editing a prop's insides belongs in the app.** [B05] makes a prop's use one selectable thing. Opening the prop file itself as a document would let its shapes be edited where they live, but a prop is not a scene and does not open as one today. It does not block the canvas arc; it is settled when the library (stage 7) says what a prop is in the app.

---

## Non-goals {#non-goals}

- **Sound, a waveform, or any question about `vhome`.** Settled in `briefs/liven-viewer-brief.md`.
- **Re-laying-out a scene when its size changes.** The frame changes; the shapes stay where they are written [B03].
- **Editing a template through a shape that uses it.** The key is written on the shape [B07].
- **Editing a `Pile` choreography.** It is code; the app plays it [B05].
- **A Save command, or unsaved changes.** Every gesture saves [B08].
- **The style editor, stills as documents, and export formats.** Stage 6; the inspector's document pane names the style and does not edit it [B11].
- **The library, drag-in props and saving a selection as a prop.** Stage 7.
- **An "insert a shape at place n" edit in `SceneFile`.** A new or duplicated shape goes last and Arrange moves it [B06], [F06].
- **SwiftUI.** AppKit and Core Graphics only, the repo's rule.

---

## Exit {#exit}

**An arc, the first of three** [B01]: the canvas. Its shape, as raw material: the engine's layout with its tests and the frame gate [B04]; the size table, File ▸ New and Format ▸ Canvas Size [B02], [B03]; the document made writable, with the edit, save, re-apply and undo path and its tests [B08], [B09], [B10]; selection and its outlines [B05]; move, then size and tilt, then snapping, nudging, delete, duplicate and Arrange, each mapped to its key [B06], [B07]; then the run of [B13]. `docs/liven.md`'s section on the app gains the canvas, `CLAUDE.md`'s layout stays true, and `briefs/overture-app-brief.md`'s status says the canvas landed and the inspector is next.

The inspector [B11] and the timeline [B12] are each an arc opened afterwards on a short brief of its own that cites this one, written when the arc before it has landed and its code can be read.

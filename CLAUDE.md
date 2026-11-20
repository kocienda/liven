# liven

Liven draws full-frame graphics, moving or still, from two text files: a scene (what is on screen and when) and a style (what it looks like). It began inside the `vids` repo as Overture, named for the opening graphic of a Tug Short; `vids` still draws those overtures with it and keeps their scenes and styles. It lives here, under its own name, so the graphics can be made for anything. An overture is one kind of scene, the kind a Short opens with; the tool, the engine and the command are Liven.

## Layout

- `Sources/LivenKit/` — the engine: `loadDrawing(scene:style:styles:props:bindings:lenient:)` gives a `Drawing`; `writeFrames` and `writeMovie` (`Output.swift`) are the outputs. Shapes are one type each under `Shapes/`, listed in `ShapeKinds.all`. `TOML.swift` is the package's own reader, internal on purpose, and lossless: `SceneFile.swift` is its public face, which reads a scene, style or prop file, changes values, shapes and notes by address, and saves without touching what an edit did not name.
- `Sources/liven/` — the command: `liven render|still|check|shapes`, with the arguments `vid scene` takes in `vids`.
- `Sources/LivenApp/` — `Liven.app`: AppKit only, a document per scene file, which it plays, watches and exports, and edits on a canvas, each gesture one edit saved at once through `SceneFile`. `Sources/LivenAppCore/` is its logic that needs no window, tested by `Tests/LivenAppTests/`: opening a scene with its styles folder and bindings (`SceneLoad`), the playback clock and frame cache (`Playback`), watching files (`Watching`), the size table and the text New and Canvas Size write (`CanvasSizes`), the one edit path with its save, re-apply and undo (`Editing`), selection (`Selection`), what a move, resize or tilt writes (`Placing`), snapping (`Snapping`), and Delete, Duplicate and Arrange (`Arranging`). The engine's `SceneLayout` (`Sources/LivenKit/Layout.swift`) says where each shape and group stands, by address, for the canvas. `Liven.xcodeproj` builds the same app; `docs/liven.md`, "The app", says how it is used.
- `Scripts/` — `bundle-app.sh` builds `Liven.app` (ad hoc signed; `--debug`, `--out`); `make-icon.sh` draws `App/AppIcon.icns` from `App/icon.toml` with `liven still`.
- `App/` — the app's `Info.plist`, its icon and the scene the icon is drawn from, shared by the bundle script and the Xcode project.
- `Tests/LivenKitTests/` — XCTest over the engine and the TOML reader: `swift test`. `Fixtures/chirp-flat.toml` is the original `chirp` of `vids`, the reference `Examples/chirp.toml` is compared with frame by frame; it is never edited. `Fixtures/vids/` holds the posted Shorts' overtures, `vhome`'s `chirp` and the two overture styles, copied unedited for `SceneFile`'s round trips, and `Fixtures/values/` the values the reader before it read from every file of that corpus; neither is ever edited.
- `Examples/` — `hello.toml`, a scene that needs nothing beside it; `chirp.toml`, the worked example of groups, anchors, `blink`, `type` and props; and `props/`, the props it uses (`phone.toml`). The tests read all three.
- `check-frames` — the frame gate: draws the posted Shorts' scenes from a `vids` checkout with this checkout's `liven` and compares every frame with the reference cache.
- `docs/liven.md` — the reference for a scene and a style. Read it before writing either.
- `briefs/` — the briefs the work is opened from. `briefs/overture-app-brief.md` is the plan for the whole app (engine additions, the AppKit app, stills, settings, the library), written before the rename, and says which stages have landed; `briefs/liven-brief.md` is the rename and what comes next, and governs where the two differ. Read both before opening an arc here.

`vids` takes this package as a local path dependency (its `Package.swift` reads `LIVEN_REPO`, else `/u/src/liven`), so a change here is a change to every `vid scene`, `vid overture` and `vid short` there.

## Rules

- **AppKit and Core Graphics only. No SwiftUI**, in the engine or in any app built on it (the user's rule, 2026-11-19 and 2026-11-20).
- **No Python** anywhere in this repo. Tooling is Swift.
- **Nothing fetched to build.** The engine depends on Apple's frameworks alone.
- **Commits are the user's.** Never commit or push from a session here; make the change, leave it in the working tree, and say which files changed.
- **The posted Shorts' frames do not move.** A change to the engine or to a shape that is not meant to alter a posted Short must leave every frame of their scenes byte for byte the same: render the scenes before and after to two folders and `cmp` every frame. `./check-frames` does it in about a minute and must print `1149 frames, 0 differ`; `docs/liven.md`, "Checking a change to the library", has the recipe behind it.

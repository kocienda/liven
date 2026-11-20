# liven

Liven draws full-frame graphics, moving or still, from two text files: a scene (what is on screen and when) and a style (what it looks like). It began inside the `vids` repo as Overture, named for the opening graphic of a Tug Short; `vids` still draws those overtures with it and keeps their scenes and styles. It lives here, under its own name, so the graphics can be made for anything. An overture is one kind of scene, the kind a Short opens with; the tool, the engine and the command are Liven.

## Layout

- `Sources/LivenKit/` — the engine: `loadDrawing(scene:style:styles:bindings:lenient:)` gives a `Drawing`; `writeFrames` and `writeMovie` (`Output.swift`) are the outputs. Shapes are one type each under `Shapes/`, listed in `ShapeKinds.all`. `TOML.swift` is the package's own reader, internal on purpose.
- `Sources/liven/` — the command: `liven render|still|check|shapes`, with the arguments `vid scene` takes in `vids`.
- `Tests/LivenKitTests/` — XCTest over the engine and the TOML reader: `swift test`.
- `Examples/hello.toml` — a scene that needs nothing beside it; the tests read it.
- `docs/liven.md` — the reference for a scene and a style. Read it before writing either.
- `briefs/` — the briefs the work is opened from. `briefs/overture-app-brief.md` is the plan for the whole app (engine additions, the AppKit app, stills, settings, the library), written before the rename, and says which stages have landed; `briefs/liven-brief.md` is the rename and what comes next, and governs where the two differ. Read both before opening an arc here.

`vids` takes this package as a local path dependency (its `Package.swift` reads `LIVEN_REPO`, else `/u/src/liven`), so a change here is a change to every `vid scene`, `vid overture` and `vid short` there.

## Rules

- **AppKit and Core Graphics only. No SwiftUI**, in the engine or in any app built on it (the user's rule, 2026-11-19 and 2026-11-20).
- **No Python** anywhere in this repo. Tooling is Swift.
- **Nothing fetched to build.** The engine depends on Apple's frameworks alone.
- **Commits are the user's.** Never commit or push from a session here; make the change, leave it in the working tree, and say which files changed.
- **The posted Shorts' frames do not move.** A change to the engine or to a shape that is not meant to alter a posted Short must leave every frame of their scenes byte for byte the same: render the scenes before and after to two folders and `cmp` every frame. `docs/liven.md`, "Checking a change to the library", has the recipe.

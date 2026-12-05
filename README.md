# Liven

Liven draws full-frame graphics, moving or still, from two text files: a
**scene**, which says what is on screen and when, and a **style**, which says
what it looks like. Shapes fly in, land, type, blink and leave on a beat you
name. Every frame is drawn by the engine itself, so the same scene renders to
the same pixels every time.

It comes as three things built on one engine:

- **LivenKit**, the engine: scenes, shapes, acts, styles and props, written out
  as PNG frames or as a movie in ProRes 4444 with alpha, H.264, or HEVC with
  alpha.
- **`liven`**, the command: render, draw a still, check a scene, list the shapes,
  print a style, and export a whole folder in one go.
- **Liven.app**, the Mac app: a document per scene that plays, watches and
  exports it. You edit on a canvas, on a timeline and in an inspector, and every
  change is saved straight back to the scene file. An assistant in the sidebar
  makes changes from a sentence.

It is Swift on AppKit and Core Graphics alone. There is no SwiftUI and nothing
is fetched to build.

## Requirements

- macOS 13 or later
- Swift 5.9 or later (Xcode or the command line tools)

## Quick start

```bash
swift run liven check  Examples/hello.toml
swift run liven still  Examples/hello.toml --out /tmp/hello.png --at 2.6
swift run liven render Examples/hello.toml --movie /tmp/hello.mov              # ProRes 4444 with alpha
swift run liven render Examples/hello.toml --movie /tmp/hello.mp4 --codec h264
swift run liven export Examples --out /tmp/out --movie                         # every scene in a folder
swift run liven shapes                                                         # the vocabulary
```

## A scene

A scene is a TOML file, `.liven` or `.toml`, though `.json` works too. It holds
a canvas, a clock, named beats, and the shapes with the acts that move them:

```toml
size = [1080, 1920]
fps = 30
end = 4.2

[beats]
answer = 2.1
out = 3.5

[[shape]]
kind = "rect"
color = "blue"
radius = 44
at = [540, 820]
size = [760, 250]
fly = { land = 0.3, from = [-1000, 0] }
exit = { at = "out", by = [0, -1600], dur = 0.5 }

[[shape]]
kind = "symbol"
name = "checkmark.circle.fill"
color = "white"
at = [540, 820]
size = [210, 210]
appear = { at = "answer" }
```

Colours are roles such as `blue`, `ink` and `ground`. The style decides what
each one looks like, so a single scene can be drawn in several looks with
`--style`. `Examples/hello.toml` is a complete scene that needs nothing beside
it. `Examples/chirp.toml` is the worked example of groups, anchors, `blink`,
`type` and props.

[`docs/liven.md`](docs/liven.md) is the full reference for scenes, styles,
props, bindings, stills and the app.

## The app

```bash
just build                       # builds, signs and reopens Liven.app; --full, --debug, --out, --no-launch
just app                         # builds and opens it, running or not
```

`just` lists every recipe; each names a script (`./build`, `./check-looks`,
`./check-frames`, `Scripts/make-icon.sh`) that says in its head what it does.
`Liven.xcodeproj` builds the same app from the same sources.

## Layout

| Path | What it is |
|---|---|
| `Sources/LivenKit/` | The engine. Each shape is one type under `Shapes/`. |
| `Sources/liven/` | The command. |
| `Sources/LivenApp/`, `Sources/LivenAppCore/` | The app, and the logic it has that needs no window. |
| `Sources/Underling/` | A foundational framework for AppKit apps (transcript, markdown, prompt entry). It knows nothing of Liven. |
| `App/` | The app's `Info.plist`, its icon, and the presets it carries. |
| `Examples/` | Example scenes and props. |
| `Looks/` | The looks check's set: the pictures `./check-looks` draws and compares. |
| `Tests/` | XCTest over the engine, Underling and the app's core. |
| `docs/liven.md` | The reference. |

## Testing

```bash
just test                        # ./check-tests, every test on several cores; test-kit, test-app, test-underling for one target
just ci                          # the tests, then the looks
```

`just looks` (`./check-looks`) is the check for engine changes. It draws a
still of every example, both built-in casts and a frame of each posted Short
with this checkout's `liven`, and compares each with its reference by how it
looks, in seconds; `./check-looks --accept` draws the references again when a
look is meant to change. `docs/liven.md`, "Checking a change to the engine",
says the rest.

`just frames` (`./check-frames`) is no longer a gate. It draws a reference set
of scenes with this checkout's `liven` and compares every frame byte for byte
against a cache. It needs a checkout of the `vids` repo, which holds those
scenes.

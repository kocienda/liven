<!-- tug-brief: b27faf03 -->
# Core Graphics out: the GPU painter paints everything

**Purpose:** Liven paints with two painters, and each shape kind is written twice. Once the user accepts the GPU painter, it becomes the only painter, and Core Graphics painting leaves the tree.

---

## Purpose {#purpose}

`briefs/instant-frames-brief.md` set the direction: one GPU painter paints everything [its B04], and "Core Graphics goes once the GPU painter is accepted" [its B05]. Its Exit item 6 is this arc: "Core Graphics removed [B05], and `./check-frames` with it." Items 1 to 5 have landed (`bebf171a`, `5f96ffd7`, `017723b9`, `6d7f1823`, `30506dfe`). Its decisions hold here and are not argued again, above all [B01] (performance over pixel-perfect frames), [B02] (any frame can be drawn alone) and [B06] (the posted Shorts' frames may change in the last bits).

**The user opened this arc after looking over the GPU painter's sheets, and that is the acceptance [instant-frames B05] waits on.** The arc records it in `spikes/gpu-painter/README.md`. The user also asked for everything that can be moved to the GPU to be moved [B08].

---

## Evidence {#evidence}

**[F01] The GPU painter passes every look.** `liven looks --painter gpu --sheets ~/Library/Caches/liven/gpu-painter-sheets` from a fresh `./build --no-launch` on 2026-12-05 ends `58 looks, 0 differ`, and it wrote one sheet a look: Core Graphics' reference, the GPU's picture and the difference. **(verified)**

**[F02] Core Graphics is still the default everywhere.** `Painter.named(in:)` in `Sources/LivenKit/GPU/Painter.swift` gives `.coreGraphics` unless `LIVEN_PAINTER=gpu`, and `Settings.painter` in `Sources/LivenAppCore/SceneLoad.swift` falls back to `.coreGraphics` too. `spikes/gpu-painter/README.md` ("Making it the default") names those two as the one change that flips it. **(verified, by reading)**

**[F03] The painter is chosen in few places.** `Painter.current` is read in `Scene.image(at:panels:)` and `Scene.image(at:scale:ground:)` (`Sources/LivenKit/Scene.swift`), `Pile.image(at:scale:ground:)` (`Sources/LivenKit/Pile.swift`), `Scene.surface` and `Pile.surface` (`Sources/LivenKit/GPU/ScenePlan.swift`, nil under Core Graphics), and in the app: the View ▸ Paint on the GPU toggle and the GPU-only Stage override in `Sources/LivenApp/DocumentWindowController.swift`, and `Painter.use(Settings().painter)` in `Sources/LivenApp/LivenApp.swift`. The command sets it from `--painter` (`Sources/liven/main.swift`). **(verified, by search)**

**[F04] Every shape kind is written twice.** A shape draws itself with Core Graphics by `Shape.draw` and lists its marks for the GPU by `Shape.ops`, and `CLAUDE.md` says "a change to a shape kind is made in both". Both are implemented in `Sources/LivenKit/Shapes/` (Basic, Figures, Path, Page, Pill, Mark, Wave, Crop, Laptop, Shape). The Core Graphics walk is `Scene.paint(_:_:ground:shadowScale:scale:)` with `paintGround`, `paintWindow` and the rest of the `paint…` family, and the pile's `bitmap(at:scale:ground:)`. **(verified, by reading)**

**[F05] `ShadowGate` exists only for Core Graphics painting.** It lives in `Sources/LivenKit/Canvas.swift` and is used by `Scene.swift`, `Pile.swift` and `Tests/LivenKitTests/ExtentTests.swift`. It serializes shadow drawing because Core Graphics now and then draws a shadow wrongly while another thread fills under a clip [instant-frames F11]. **(verified, by search)**

**[F06] The looks' references are Core Graphics pictures, and the GPU may not redraw them.** `liven looks --accept` is refused under `--painter gpu` ("The references are Core Graphics' own until the GPU painter is accepted", `Sources/liven/main.swift`). `spikes/gpu-painter/README.md`: "The looks' references stay Core Graphics' until they are drawn again on purpose." **(verified, by reading)**

**[F07] Many tests compare the two painters.** `Tests/LivenKitTests/GPUPainterTests.swift` holds GPU pictures against Core Graphics references taken with `Painter.during(.coreGraphics)`. `Tests/LivenAppTests/SceneLoadTests.swift` asserts that `Settings.painter` falls back to `.coreGraphics`. `ExtentTests` checks Core Graphics' layer sizes and `ShadowGate`. **(verified, by search)**

**[F08] `./check-frames` is threaded through the tree.** Besides the script, it appears in the `Justfile` (`frames`), `.tugtool/config.toml` (a declared runner), `build`'s comments, `CLAUDE.md`, `README.md`, `docs/liven.md` ("Checking a change to the engine") and older briefs. It compares frames byte for byte against a Core Graphics cache, which cannot survive the painter change [instant-frames F14]. **(verified, by search)**

**[F09] Core Graphics also serves as a bitmap library, not a painter.** `makeCanvas` (`Canvas.swift`), the looks comparison's `LookBitmap`, the export's copy of a read-back frame into the writer's pixel buffer (`Output.swift`), the sheets (`StripSheet`, `CastSheet`, `StoryboardSheet`), `Animatic`'s slate, `Guides` and the app's thumbnails all compose finished pictures with Core Graphics. The GPU painter itself uses Core Text for glyph outlines and hands images (pictures, color glyphs) to Metal as bitmaps. **(verified, by search; read one by one in [F11] and [F12])**

**[F10] `vids` reaches Liven only through the painter switch's callers.** The checkout is `/u/src/vids`, at `/Users/kocienda/Mounts/u/vids` from this machine. Its Swift calls into `LivenKit` are `writeMovie` and `writeFrames` (`Sources/vid/Vid.swift`, `Sources/vid/SceneCommand.swift`, `Sources/ComposeKit/Short.swift`) and `drawing.image(at:panels:)` (`SceneCommand.swift`). All of them follow `Painter.current`. Nothing in `vids` names `LIVEN_PAINTER`, `Painter` or `check-frames`. Its `tools/` (`caption-render`, `title_tag.swift`, `url_tag.swift`) draw their own pictures with Core Graphics and do not use Liven. Its `CLAUDE.md` still says Liven is "AppKit and Core Graphics only" and that a change keeps the Shorts' frames "byte for byte the same", which has been untrue since the looks check landed. **(verified, by search)**

**[F11] Five places outside `Scene.image` paint a movie's things with Core Graphics.**
- `Animatic.init` (`Sources/LivenKit/Animatic.swift`) paints each empty shot's card with `scene.paintCard` into a `makeCanvas`. The GPU already plans cards (`cardOps` in `Sources/LivenKit/GPU/ScenePlan.swift`).
- `Animatic.slateImage` takes the slate movie's frame, which already follows the painter, and sets the shot's head, name and note over it with `Scene.setLines` on a Core Graphics context.
- `Pile.bitmap` and its `Window.paint` (`Sources/LivenKit/Pile.swift`) are the pile's Core Graphics painter, beside `Pile.plan`.
- `Window.paint` in `Sources/LivenKit/Shapes/Basic.swift`, and `Paint.fill` / `Fill.fillAdded` with `Gradient.draw` (`Paint.swift`, `Gradient.swift`), are reached only from `Shape.draw`.
- `ShadowGate.beside { paintCard … }` in `Scene.swift` belongs to the Core Graphics walk.

**(verified, by reading each call site of `makeCanvas`, `CGContext(`, `paintShape`, `paintCard`, `paintGround`, `paintWindow`, `Window.paint` and `shape.draw`)**

**[F12] Everything else that uses Core Graphics handles finished pictures or draws a reader's annotations, never a movie's things.**
- Pictures composed into a sheet with labels, bars and grids: `CastSheet`, `Strip`/`StripSheet`, `StoryboardSheet`, `SpikeRound`'s index.
- Guide marks over a still: `Drawing.image(at:scale:ground:guides:)` in `Guides.swift`.
- Bitmaps read or converted:
  - `LookBitmap` and `LookRun` (`Looks.swift`, `LookRun.swift`).
  - The export's copy into the writer's pixel buffer (`Output.swift`).
  - A glyph rasterized to be thinned (`Handwriting.swift`).
  - The app's thumbnails and scaled pictures (`LibraryPictures`, `CastCompletion`, `PromptContext`, `ReferenceReading`, `CanvasView`'s small copy).
  - `FrameSurface.surfaced` (`CanvasView.swift`), which copies a finished image onto an `IOSurface` for the Stage.
- `makeCanvas` itself, which those callers use as a blank bitmap.

**(verified, by reading each call site)**

---

## Decisions {#decisions}

**[B01] The GPU painter becomes the default first, as its own step.** `Painter.named(in:)` and `Settings.painter` fall back to `.gpu` [F02]. This is the one change the acceptance record names, so it lands and is checked before anything is deleted. If something goes wrong after it, the way back is still there.

**[B02] The looks' references are drawn again by the GPU painter, on purpose, before Core Graphics goes.** Lift `--accept`'s refusal under `--painter gpu`, draw the references once by the GPU, and run `./check-looks` green against them. After this the check measures the GPU against itself, which is what holds the painter from here on [instant-frames B07]. The diff of what moved is the user's last look at the change.

**[B03] Then the Core Graphics painter is removed, completely.** That means the `coreGraphics` case of `Painter` and every branch on it [F03], `Scene.paint` and the `paint…` family, `Pile.bitmap`, each kind's `Shape.draw` [F04], `ShadowGate` [F05], the View ▸ Paint on the GPU toggle and its `Settings.painter` key, and `--painter` on the command. If `Painter` is left with one case, it goes. Each shape kind is then written once, and `CLAUDE.md` says so.

**[B04] Core Graphics stays as a bitmap library, and Core Text stays for glyphs.** The user confirmed this. Making a canvas, composing finished pictures into sheets, the looks comparison's bitmaps, the export's copy into the writer's pixel buffer, thumbnails, and handing images and color glyphs to Metal all stay [F09]. The line is drawn by what the code does: anything that turns a movie's shapes into pixels goes to the GPU, and anything that handles pictures already made stays. A caller that paints shapes into a context of its own outside `Scene.image` is found and moved to the GPU, never kept as a second painter.

**[B05] `./check-frames` goes, everywhere it is named.** That means the script, the `frames` recipe, the runner in `.tugtool/config.toml`, and the lines in `build`, `CLAUDE.md`, `README.md` and `docs/liven.md` [F08]. Older briefs are records and are left as written.

**[B06] Tests that compare the two painters are rewritten as GPU tests or deleted, never left red.** A test whose guarantee is "the GPU matches Core Graphics" [F07] is moved to a guarantee about the GPU's own picture (against a looks reference, or a fixed property such as a pixel's color or a layer's extent), or deleted when the looks check already holds it. A test asserting the Core Graphics default is changed to assert the GPU default. Each removal is named in the commit message.

**[B08] Everything that paints a movie's things moves to the GPU [F11], and nothing that paints them stays on Core Graphics.** The user asked for everything that can be moved to be moved.
- **The animatic's empty-shot cards** are painted by a GPU plan of the card alone, from the same `cardOps` the Stage uses.
- **The slate's lines** (head, name and note) become text shapes of the slate movie that `Animatic.slateScene` writes. The slate then comes whole from one GPU picture, and `Animatic.slateImage` has nothing to set over it.
- **The pile** paints only through `Pile.plan`.
- **The Core Graphics paint helpers go with `Shape.draw`:** `Window.paint`, `Paint.fill`/`Fill.fillAdded`, `Gradient.draw`, `Scene.paintShape`, `paintEdge`, `paintCard`, `paintGround` and `paintWindow`. Where a helper also feeds the GPU's ops (for example a function that builds a path or a color both use), the shared part stays and only the drawing into a `CGContext` goes.

**[B09] Sheets' chrome and guide marks stay on Core Graphics.** These are drawn for a person reading a sheet or a still: labels, length bars, grids and the guide overlay [F12]. They are not a movie's things, so the movie painter never sees them, and moving them would put non-movie drawing into `FramePlan` for no gain in speed. Every movie picture they show already comes from the GPU through `image(at:…)`. Like the app's selection handles drawn by AppKit, they are interface drawing. They would move only if the user asks.

**[B10] `vids` needs no code change.** Its calls follow the default [F10], so once the default flips its overtures and Shorts are painted on the GPU. The arc updates the stale sentence in `vids`' `CLAUDE.md` in that checkout, to say Liven paints with Metal and holds the Shorts by how they look. That edit is left uncommitted there and named in the arc's report, since commits in `vids` are the user's and the join does not carry it. `vid short` and `vid overture` are run once on a posted Short as the check that the GPU paints headless under `vids`.

**[B07] The GPU painter must also paint headless.** `liven`, the tests and `vids` run with no window. The GPU painter already does (`liven looks --painter gpu` ran from the shell [F01]). A Mac with no Metal device is not supported, and the error says so plainly rather than falling back.

---

## Open Questions {#open-questions}

None. What `vids` needs is settled by [F10] and [B10], and which callers paint a movie's things by [F11], [F12], [B08] and [B09].

---

## Non-goals {#non-goals}

- **Keeping Core Graphics as a fallback or a second painter.** Instant-frames' [B04] and [B05] ruled out two painters, and [B07] here says no fallback.
- **Removing Core Graphics as a bitmap library, or Core Text.** [B04].
- **Making the GPU's sampling cheaper, keeping its geometry across loads, or matching the Stage's override to the read edit.** `spikes/gpu-painter/README.md` and `briefs/load-memory-export-brief.md` name each as work of its own.
- **Editing older briefs that name `./check-frames`.** They are records.

---

## Exit {#exit}

**An arc**, `core-graphics-out`, opened once the user accepts the GPU painter. It works in the order [B01] → [B02] → [B03], and the tree is green after each. First the default flips and the full tests and looks run. Then the references are redrawn by the GPU and accepted. Then Core Graphics painting, `ShadowGate`, the toggle, `--painter` and `./check-frames` are removed, the comparison tests are rewritten or deleted, and `CLAUDE.md`, `README.md`, `docs/liven.md` and `spikes/gpu-painter/README.md` are updated to say there is one painter. The callers of [B08] move to the GPU before the Core Graphics walk is deleted, so nothing paints through a helper that is about to go. `vids`' `CLAUDE.md` is updated and `vid` is run once on a posted Short [B10].

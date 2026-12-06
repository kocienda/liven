<!-- tug-brief: b27faf03 -->
# Core Graphics out: the GPU painter paints everything

**Purpose:** Liven paints with two painters, and each shape kind is written twice. Once the user accepts the GPU painter, it becomes the only painter, and Core Graphics painting leaves the tree.

---

## Purpose {#purpose}

`briefs/instant-frames-brief.md` set the direction: one GPU painter paints everything [its B04], and "Core Graphics goes once the GPU painter is accepted" [its B05]. Its Exit item 6 is this arc: "Core Graphics removed [B05], and `./check-frames` with it." Items 1 to 5 have landed (`bebf171a`, `5f96ffd7`, `017723b9`, `6d7f1823`, `30506dfe`). Its decisions hold here and are not argued again, above all [B01] (performance over pixel-perfect frames), [B02] (any frame can be drawn alone) and [B06] (the posted Shorts' frames may change in the last bits).

**This arc opens only after the user accepts the GPU painter**, by eye, on the sheets `spikes/gpu-painter/README.md` names. Until then nothing here starts.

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

**[F09] Core Graphics also serves as a bitmap library, not a painter.** `makeCanvas` (`Canvas.swift`), the looks comparison's `LookBitmap`, the export's copy of a read-back frame into the writer's pixel buffer (`Output.swift`), the sheets (`StripSheet`, `CastSheet`, `StoryboardSheet`), `Animatic`'s slate, `Guides` and the app's thumbnails all compose finished pictures with Core Graphics. The GPU painter itself uses Core Text for glyph outlines and hands images (pictures, color glyphs) to Metal as bitmaps. **(verified, by search; which of these paint shapes rather than compose pictures was not read one by one)**

**[F10] What `vids` needs was not checked.** `vids` takes this package by path and draws the overtures from the command line. Its checkout is not reachable from this machine's mount, so whether its scripts name `LIVEN_PAINTER`, `./check-frames` or Core Graphics was not read. **(not verified)**

---

## Decisions {#decisions}

**[B01] The GPU painter becomes the default first, as its own step.** `Painter.named(in:)` and `Settings.painter` fall back to `.gpu` [F02]. This is the one change the acceptance record names, so it lands and is checked before anything is deleted. If something goes wrong after it, the way back is still there.

**[B02] The looks' references are drawn again by the GPU painter, on purpose, before Core Graphics goes.** Lift `--accept`'s refusal under `--painter gpu`, draw the references once by the GPU, and run `./check-looks` green against them. After this the check measures the GPU against itself, which is what holds the painter from here on [instant-frames B07]. The diff of what moved is the user's last look at the change.

**[B03] Then the Core Graphics painter is removed, completely.** That means the `coreGraphics` case of `Painter` and every branch on it [F03], `Scene.paint` and the `paint…` family, `Pile.bitmap`, each kind's `Shape.draw` [F04], `ShadowGate` [F05], the View ▸ Paint on the GPU toggle and its `Settings.painter` key, and `--painter` on the command. If `Painter` is left with one case, it goes. Each shape kind is then written once, and `CLAUDE.md` says so.

**[B04] Core Graphics stays as a bitmap library, and Core Text stays for glyphs.** The user confirmed this. Making a canvas, composing finished pictures into sheets, the looks comparison's bitmaps, the export's copy into the writer's pixel buffer, thumbnails, and handing images and color glyphs to Metal all stay [F09]. The line is drawn by what the code does: anything that turns a movie's shapes into pixels goes to the GPU, and anything that handles pictures already made stays. A caller that paints shapes into a context of its own outside `Scene.image` is found and moved to the GPU, never kept as a second painter.

**[B05] `./check-frames` goes, everywhere it is named.** That means the script, the `frames` recipe, the runner in `.tugtool/config.toml`, and the lines in `build`, `CLAUDE.md`, `README.md` and `docs/liven.md` [F08]. Older briefs are records and are left as written.

**[B06] Tests that compare the two painters are rewritten as GPU tests or deleted, never left red.** A test whose guarantee is "the GPU matches Core Graphics" [F07] is moved to a guarantee about the GPU's own picture (against a looks reference, or a fixed property such as a pixel's color or a layer's extent), or deleted when the looks check already holds it. A test asserting the Core Graphics default is changed to assert the GPU default. Each removal is named in the commit message.

**[B07] The GPU painter must also paint headless.** `liven`, the tests and `vids` run with no window. The GPU painter already does (`liven looks --painter gpu` ran from the shell [F01]). A Mac with no Metal device is not supported, and the error says so plainly rather than falling back.

---

## Open Questions {#open-questions}

- **What `vids` needs** [F10]. Read its scripts and `Package.swift` for `LIVEN_PAINTER`, `check-frames` and anything that assumes Core Graphics, and change them with this arc, since a change here is a change to every `vid scene` there.
- **Which Core Graphics callers paint shapes, not pictures** [F09]. Read `Animatic`, `Guides` and the sheets one by one against [B04]'s line. Anything that paints shapes is moved to the GPU.

---

## Non-goals {#non-goals}

- **Keeping Core Graphics as a fallback or a second painter.** Instant-frames' [B04] and [B05] ruled out two painters, and [B07] here says no fallback.
- **Removing Core Graphics as a bitmap library, or Core Text.** [B04].
- **Making the GPU's sampling cheaper, keeping its geometry across loads, or matching the Stage's override to the read edit.** `spikes/gpu-painter/README.md` and `briefs/load-memory-export-brief.md` name each as work of its own.
- **Editing older briefs that name `./check-frames`.** They are records.

---

## Exit {#exit}

**An arc**, `core-graphics-out`, opened once the user accepts the GPU painter. It works in the order [B01] → [B02] → [B03], and the tree is green after each. First the default flips and the full tests and looks run. Then the references are redrawn by the GPU and accepted. Then Core Graphics painting, `ShadowGate`, the toggle, `--painter` and `./check-frames` are removed, the comparison tests are rewritten or deleted, and `CLAUDE.md`, `README.md`, `docs/liven.md` and `spikes/gpu-painter/README.md` are updated to say there is one painter. `vids` is read and changed alongside.

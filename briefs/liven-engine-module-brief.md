<!-- tug-brief: a9350b13 -->
# The engine module

**Purpose:** The painter and the math an engine in depth needs have no home of their own: the painter sits inside `LivenKit` beside the movie language, and there is no vector math at all. This piece makes the module the rest of the work lands in, and changes no picture.

It is the second piece of `briefs/liven-engine-in-depth-brief.md`, cited here as the direction, and follows `briefs/liven-depth-y-up-brief.md`.

---

## Purpose {#purpose}

The user, 2026-12-06: "be interested to push down this support as low as it should go, whether we need Underling pieces maybe for some math, or whether this goes into LivenKit. You know, maybe we need a new infrastructure module called LivenEngine? I would really like this to turn out to be a solid engine, like a developer might make for themselves if they're building their own game."

---

## Evidence {#evidence}

**[F01] The painter can be lifted out.** — The direction's [F06]: the painter's nine files name `LivenError`, `Fill`, `Shape`, `Scene` and `ShapeFrame` and nothing else of the engine's, and `ScenePlan.swift` is the one file that walks a scene into a plan. **(verified by a count; nothing was moved or built)**

**[F02] There is no vector math.** — The direction's [F07]. Points are `CGPoint`, transforms `CGAffineTransform`, and Bingo's point in depth is three `Double`s in an enum case. **(verified)**

**[F03] One package, five targets.** — `Package.swift`: `Underling`, `LivenKit`, `liven`, `LivenAppCore`, `LivenApp`, at swift-tools 5.9. `Liven.xcodeproj` builds the same sources, and `vids` takes the package's `LivenKit` product by path. `Package.swift`'s comment on `LivenKit` still names Core Graphics as a painter. **(verified)**

**[F04] The painter's shaders are text in a Swift file.** — `Shaders.swift`, compiled when the first picture is painted, so the painter brings no resource of its own. `LivenKit`'s two resources are the fonts and the style folders. **(verified by reading `CLAUDE.md` and the file's head)**

---

## Decisions {#decisions}

**[B01] A new target, `LivenEngine`, which `LivenKit` depends on.** The direction's [B06]. It depends on Apple's frameworks alone and imports nothing of `LivenKit` or Underling.

**[B02] The painter moves into it whole.** `PaintOp`, `FramePlan`, `Tessellator`, `LayerAtlas`, `PaintStore`, `Shaders`, `MetalPainter`, `PaintTiming` and the glyph marks, with what they need of paint (`Fill`, `Gradient`) and the error type. `ScenePlan.swift` stays in `LivenKit`: it is the movie language handing the engine a picture. Where a painter file names `Shape`, `Scene` or `ShapeFrame`, the name is replaced by what the painter in fact needs of it, so the engine never learns what a scene is.

**[B03] The math is written here, on `simd`, with tests of its own.** A point and a direction in depth, a turn (a quaternion), a transform (a 4 by 4 matrix, with an affine's place in it), a plane, a ray, a box, and a camera's two matrices for an orthographic and a perspective lens, in the direction's axes ([B05] there). A new test target, `LivenEngineTests`, holds them by numbers. Nothing draws with them yet.

**[B04] No picture and no behavior changes.** `./check-tests` is green and `./check-looks` ends with 0 differing. `vids` builds against the package unchanged.

**[B05] The records are put right in the same piece.** `Package.swift`'s comments, `CLAUDE.md`'s layout, and `Liven.xcodeproj` and its workspace, so the shared scheme builds and tests the new target.

---

## Open Questions {#open-questions}

- **How much of the painter's surface becomes public.** Swift 5.9 has `package` access, which would keep the painter's types out of what `vids` sees. Whether `LivenKit` then re-exports anything is settled by building `vids` against the result.
- **Whether `Tessellator`'s kept work and `PathMeasure` travel together.** A reading of what `Tessellator` and `PaintStore` call outside the nine files settles the exact list in [B02].

---

## Non-goals {#non-goals}

- **Any change to what is painted.** The painter in depth is the next piece.
- **Splitting `LivenKit` further.** Bingo, the cast and the shots stay where they are.
- **Math in Underling.** The direction's [B06].

---

## Exit {#exit}

**An arc.** Its first steps, in order: read what each painter file calls outside the nine and fix the list; make the target and move the files, building after each; write the math and its tests; build `vids`; update the Xcode project, `Package.swift`'s comments and `CLAUDE.md`; run the tests and the looks.

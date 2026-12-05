<!-- tug-brief: 55fa2e8b -->
# Instant frames: draw only what changed, on every core, on the GPU

**Purpose:** A large movie makes Liven slow at everything: opening, stepping a frame, selecting, editing. The engine redraws and reloads everything for every gesture on one core, and never uses the GPU; the user wants the whole machine used and the app instant.

---

## Purpose {#purpose}

`spikes/target-frames/individual.liven` (232 uses of one cast member, 41,655 shapes, 8,882 groups, 271 frames) beach-balled nearly everywhere in the app. A first pass of fixes (commit `019490b4d3`) took the worst of it away, and the user's answer was:

> "Okay, this is basic performance improvement. Now I want amazing performance improvement. … I don't see that there's any reason why this shouldn't be freaking instant to move from frame to frame."

> "Why are we only using one thread? We have ***16 cores*** on this machine. Let's use the compute power that we have."

> "I want to use the GPU. Good God, of course I want to use the GPU to get as much performance out of the available hardware as possible."

> "If one thing has to be chosen between 1) pixel-perfect renderings, and 2) ***excellent*** performance in using the app, I choose #2!!!"

The movie is not to be shrunk, simplified or rewritten to get there. The fix is in the engine and the app.

---

## Evidence {#evidence}

All timings are from the optimized build (`./build`) on the live `spikes/target-frames/individual.liven` as of 2026-12-04, by `sample` on the running app and command, unless a finding says otherwise.

**[F01] The machine is an M4 Max: 16 cores (12 performance, 4 efficiency), 128 GB of memory, a 40-core GPU with Metal 4.** Read from `sysctl` and `system_profiler`. One 1920 × 1080 frame is 8.3 MB, so all 271 frames of this movie are 2.2 GB, under 2% of memory. **(verified)**

**[F02] The engine uses one core.** `Sources/LivenKit` has no `concurrentPerform`, no concurrent queue and no reading of the processor count. A load, a layout and one frame's draw each run start to finish on one thread. **(verified, by search)**

**[F03] The app draws frames ahead on at most 8 threads, one whole frame a thread.** `DocumentWindowController.fillers = min(8, activeProcessorCount - 2)`, on `com.kocienda.liven.fill`. It helps Play and does nothing for the frame being waited on. **(verified)**

**[F04] A frame step blocks the main thread about 115 ms.** Ten steps cost 1,152 ms of main thread, all under `DocumentWindowController.go(to:)` → `showSelection()` → `Scene.layout(at:)`, which poses every shape again because the time changed. **(verified)**

**[F05] One frame's draw takes about 370 ms on one thread, and little of it is painting.** `liven still` less `liven check` on the same file. Of the fill threads' time in `Scene.image`: about 68% is under `framePose` (with `posed`, `frameOutline`, `clip`, `groupPose`, `lineScale`), about 19% is transparency layers, about 9% is path clipping in `CGPathCreateCopyByNormalizing`, and about 6% is `CGContextDrawPath`. **(verified)**

**[F06] The movie has about ten distinct pictures in 271 frames, and every frame is drawn from nothing.** Each page is a group that appears at its second (`appear = { at = n, dur = 0.02 }`) and nothing moves between. Stills at 0.5 s and 0.9 s, and at 2.5 s and 2.9 s, are byte-identical by `cmp`. **(verified)**

**[F07] Earlier pages never leave.** No page group has an `exit` or a `hide`; each later page covers the ones before with an opaque ground. By the last page every shape of every page is posed and painted under the one that shows. **(verified, by reading the movie)**

**[F08] Almost everything in the movie rests.** 10,088 things carry `frame` formulas, and the whole sweep of them over 271 frames takes 0.4 s since resting things are swept once (`Scene.restsThroughout`, `Actor.rests`). The movie names no `physics`, `echo`, `clock` or wobble. **(verified)**

**[F09] The load takes 9.8 s on one core, on the main thread.** By part: `CastMembers.expand` about 5.5 s (`BingoValues.evaluate` 3.5 s, a `Bingo.Program` parsed per use 0.9 s, filling 0.5 s, `keepFrame` 0.3 s), the rest of `Scene.init` about 3 s, `sweepFrames` 0.4 s. It was 2.6 s on the round-7 copy of the movie: the member's `bingo` block now reads `$params`, so uses with their own params share no expansion work (`CastMembers.MadeKey`). **(verified)**

**[F10] An open and every committed edit are each one such load, synchronously, on the main thread.** `Document.load` on open; `Document.perform` → `Editing.perform(check:)` on an edit. Drag previews already load off the main thread, one at a time (`Document.previewLater`), so a drag does not block but its picture lags by one load. **(verified)**

**[F11] Shadows are drawn one at a time across all threads.** `ShadowGate` in `Canvas.swift`: Core Graphics now and then draws a shadow wrongly while another thread fills translucent shapes under a clip. It is a ceiling on how far Core Graphics painting can be spread across cores. **(verified, by reading; the cost was not measured)**

**[F12] The Stage already shows a frame through a layer.** `CanvasView` sets `layer.contents` to the finished frame. The GPU is used for nothing else; there is no Metal in the tree. **(verified, by search)**

**[F13] "Core Graphics only" was never the user's rule.** The line "AppKit and Core Graphics only. No SwiftUI" entered `CLAUDE.md` in the first commit (`3d71f017`, 2026-11-20). The user's recorded words are about SwiftUI ("AppKit. Definitely.", `briefs/overture-app-brief.md` [B02]). The user, 2026-12-04: "I never added this somehow." **(verified)**

**[F14] A GPU painter will not give Core Graphics' bytes.** Antialiasing, shadows, gradients and small type differ in the last bits. This is inference from how the two rasterize, not a measurement; it is why the byte gate cannot survive the painter. `./check-frames` compares 1,149 frames of the posted Shorts byte for byte in about a minute.

**[F15] Formula work does not suit the GPU.** Posing and the load are an interpreter walking a tree per thing (`Bingo.Context.value`, `call`). The 12 performance cores are what speed it up. Inference from the profile's shape.

**[F16] The first pass is in the tree.** Commit `019490b4d3`: the layout in one walk and kept for the last time asked, resting things swept once, still formulas' values shared, uses of one member sharing an entry's work, drag previews off the main thread. On the round-7 copy it took `liven check` from 9.1 s to 2.6 s, opening from about 25 s to 2.4 s of main thread, and a step from seconds to 91 ms. **(verified at the time; the movie has since grown, [F09])**

---

## Decisions {#decisions}

**[B01] Performance wins over pixel-perfect frames.** The user's rule, 2026-12-04. During playback, scrubbing and editing, pixel-perfect drawing does not matter; where it conflicts with excellent performance in the app, performance wins. It is written into `CLAUDE.md`'s rules.

**[B02] Any frame can be drawn alone.** A frame's picture comes from the movie and its time, with no regard to the frames before it, and looks as it should. Everything kept between frames (a span's picture, a rest pose, geometry on the GPU) is a shortcut to that picture and never a different one. This is the guarantee that replaces byte-exactness, and each kept thing is tested against it.

**[B03] The GPU is used, and "Core Graphics only" is struck.** The rule is AppKit, no SwiftUI [F13]. Metal sits under an AppKit view. `CLAUDE.md` now says so.

**[B04] One GPU painter paints everything.** Metal paints every shape kind, for the Stage, Play, `liven still`, `liven render` and every export, so what is seen is what is written. The scene is retained on the GPU: a resting shape's geometry is built once and stays; a frame is a pass over what is kept, with new transforms, opacity and geometry only for what moves. One painter, not a fast one for the Stage and an exact one for files: two painters is every shape written twice and a Stage that can differ from its export.

**[B05] Core Graphics goes once the GPU painter is accepted.** The user: "yes". Until then it stays as the reference the GPU painter is brought up against, shape kind by shape kind behind a switch, each kind accepted by the user's eye on a sheet. Glyph outlines still come from Core Text.

**[B06] The posted Shorts' frames may change in the last bits.** The user: "ok". `vids` draws them with this engine, so they move when the painter lands [F14]. A change that is not meant to alter how a Short looks must still leave it looking the same.

**[B07] The byte gate is replaced by a check of looks.** `./check-frames` is no longer a gate. Its replacement compares a small set of reference pictures (the examples' stills, both cast sheets, a frame from each posted Short) and runs in seconds. The tolerance, in the user's words: "a pixel or two will never be noticed by a human in most cases". A difference of a pixel or two passes; the check fails only on a difference a viewer would see. Until the replacement exists, `./check-frames` still says whether a change that leaves the painter alone moved a frame.

**[B08] A frame is drawn only when something changed.** From the schedule, the engine works out change spans: the times at which anything starts, ends or runs (an act's stretch, a formula that reads the time, a simulation, a wobble, an echo, a clock). Two times in one quiet span share a picture and a layout, and the frame cache and `Scene.layout(at:)` key on the span, not the time. For this movie a step inside a page is a lookup [F06]. It needs no GPU and comes first.

**[B09] What rests is posed once.** A thing that rests under groups that all rest has one pose, outline, clip and line scale for the whole movie. They are worked out once at load, in chunks across the performance cores, and read by the painter and by the layout. A changing frame poses only what moves [F05, F08].

**[B10] Work that must be done is spread across the performance cores.** The load: cast members' uses expanded in parallel and merged in file order, and the sweep of `frame` formulas a chunk of frames a core where no simulation or look-back ties frames together [F09]. Posing likewise [B09]. Each parallel step splits by index, shares no mutable state and merges in order, so it gives what one thread gives, and a test holds it to that. The worker count is the performance cores, leaving the main thread free. The filler cap of 8 goes [F03].

**[B11] The load stops repeating itself.** A formula and a `bingo` block are parsed once per distinct text, and each use's expansion is kept across loads, keyed by the member's text, the use's own table and the context it reads, so an edit re-expands the one use it touched. Parallel expansion alone is capped by the roughly 3 s of `Scene.init` that is serial today [F09].

**[B12] Nothing loads on the main thread.** The open and the committed edit load off it; the Stage shows the picture it has until the new one lands, as drag previews do now [F10].

**[B13] The Stage answers at once.** With the GPU painter, a drag, a nudge or a typed place moves the thing on the GPU in the same display frame; the load behind the edit confirms it. The picture never waits on a load.

**[B14] Export goes through the GPU painter.** Frames are painted on the GPU, read back and handed to the writer in order, with posing for the frames ahead on the CPU cores.

**[B15] The order.** The user: "This all seems right." First change spans [B08] and rest poses [B09], which need no GPU and make stepping this movie instant. Then the load and the edit [B10, B12]. Then the GPU painter [B04], the large piece, with the Stage answering at once [B13] as soon as it draws enough to show a movie. Then the rest of the load [B11] and export [B14]. Core Graphics is removed last [B05].

**[B16] The targets, none measured yet.**

| Gesture | Now | Target |
|---|---|---|
| Step inside a quiet span | 115 ms main thread, 370 ms draw | under 5 ms, no draw |
| Step into a new span | same | one display frame |
| Play | frames drawn ahead on 8 threads | every frame painted live at the movie's rate |
| Drag a sprite on the Stage | picture lags by one load | moves with the pointer at the display's rate |
| Load (open, edit) | 9.8 s, one core, main thread | under 1.5 s across cores; an edit of one use well under 1 s |
| Committed edit | blocks 9.8 s | no block |
| The frame check | about a minute, bytes | seconds, looks |

---

## Open Questions {#open-questions}

- **What every caller of `Document.perform` assumes.** Callers read the new drawing on return today. Moving the committed edit off the main thread [B12] changes that for each of them; which callers there are and what each needs was not read for this brief. Reading them settles it.
- **How the looks check measures a difference.** The tolerance is decided in words [B07]; the measure that means "a viewer would see it" (how many pixels, how far off, over what area) is not. A first measure tried against the Core Graphics and GPU pictures of one cast sheet settles it.
- **How much of a frame is its own draw for each shape kind on the GPU.** The few-millisecond frame of [B04] is a design expectation. The first shape kinds painted on this movie settle whether it holds.
- **What `vids` needs.** It takes this package by path and draws from the command line; whether its builds and scripts need anything for a Metal painter was not checked.

---

## Non-goals {#non-goals}

- **Changing the movie.** The individual's look, its rig and the sheet's pages stay as they are. If a movie must be written differently to be fast, that is said and proposed, not done.
- **Byte-identical frames.** Not across changes, not across Macs [B01]. If a gate of bytes is ever wanted again, the painter would have to be written for it from the start.
- **Two painters.** A GPU painter for the Stage with Core Graphics kept for files was sketched and dropped [B04, B05].
- **A canvas kept as bytes and copied in under the changing things, and one frame painted in bands on several cores.** Both were in the sketch to speed Core Graphics painting while holding its bytes. The GPU painter does their job, and [F11] caps the second.
- **Formula work on the GPU.** [F15].
- **SwiftUI, Python, anything fetched to build.** The standing rules.

---

## Exit {#exit}

**Arcs, more than one, in the order of [B15].** This brief is the whole direction; the work is too large for one arc, and the pieces land apart:

1. **Change spans and rest poses** [B08, B09]. The engine works out the spans and the rest poses; the app's frame cache and the layout key on the span. Checked by frame independence [B02] on every example and by the step timings of [B16].
2. **The load on every core, off the main thread** [B10, B12]. Parallel expansion and sweep, each held to its one-thread result; then the open and the committed edit, starting from a reading of `Document.perform`'s callers.
3. **The looks check** [B07], before the painter, so the painter has something to be accepted against.
4. **The GPU painter** [B04, B13], kind by kind behind a switch, each kind accepted on a sheet; the Stage answering at once when it can show a movie.
5. **The load's memory and export** [B11, B14].
6. **Core Graphics removed** [B05], and `./check-frames` with it.

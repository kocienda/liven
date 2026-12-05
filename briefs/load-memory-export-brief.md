<!-- tug-brief: e559fc01 -->
# A load that remembers, and an export with no spare copies

**Purpose:** Opening the large movie still takes over five seconds and every edit pays that again, because a load remembers nothing of the load before it and its workers spend most of their time waiting on one another. This is the fifth piece of `briefs/instant-frames-brief.md`: the load stops repeating itself, and export sheds what is left of its cost.

---

## Purpose {#purpose}

`briefs/instant-frames-brief.md` set the direction, and three of its pieces have landed: change spans and rest poses, the load across cores and off the main thread, and the GPU painter. Its decisions hold here and are not argued again, above all its [B01] (performance over pixel-perfect frames) and [B02] (any frame can be drawn alone). This brief is its Exit item 5, "the load's memory and export", from its [B11] and [B14], started from what the tree has today.

The user's words, from that brief, are still the measure:

> "Why are we only using one thread? We have ***16 cores*** on this machine. Let's use the compute power that we have."

> "I don't see that there's any reason why this shouldn't be freaking instant to move from frame to frame."

The target that brief set for the load, in its [B16], was under 1.5 s across cores, and an edit of one use well under 1 s. Neither is met.

---

## Evidence {#evidence}

All timings are from `./Liven.app/Contents/Resources/liven`, built 2026-12-05 12:07 (one commit behind `main`, which has since gained params in time), on `spikes/target-frames/individual.liven` as it stands on 2026-12-05: 68,677 shapes and 301 frames at 1920 × 1080, larger than when the first brief measured it. The machine is the M4 Max of that brief's [F01], with 12 performance cores.

**[F01] The load takes 5.3 s of wall time and 13.4 s of processor time.** `time liven check … >/dev/null` gives 5.45 s real, 13.89 s user; `time liven still … --at 0 --painter gpu` gives 5.34 s real, 13.39 s user. Twelve workers running freely for the expansion's share would use far more processor than that. **(verified)**

**[F02] The expansion's workers wait on one lock for about 60% of their time.** `sample` on `liven check` shows the twelve `Cores.perform` workers of `CastMembers.expand` with about 26,000 thread samples between them, and 15,589 of the whole process's samples at the top of stack in `__psynch_mutexwait`. Summed by the frame above the wait: `ExpandMemos.keep`, `made`, `pose`, `keep(pose:)` and `keep(part:)` and the `memoKey` and `body` closures that call them carry nearly all of it, with `Bingo.Symbol.Table.intern` next at about 1,100. `ExpandMemos` (`Sources/LivenKit/CastMemberFile.swift`, about line 1573) guards eight dictionaries with one `NSLock`, and a lookup hashes its `MadeKey`, three values of which two are strings and a list of strings, while holding it. **(verified)**

**[F03] The expansion is about half the load, and the rest is serial.** By the main thread's samples in the same run: `CastMembers.expand` 51% (the main thread waiting on its workers, then about 170 samples freeing `ExpandMemos`), `Scene.sweepFrames` 14%, building the shapes 11% (`PathShape.init`, `LimbShape.init` and `Paint.init` under `ShapeKinds.all`'s closures, one at a time on the main thread), and the remaining quarter of `Scene.init` in pieces of 2% and under. **(verified)**

**[F04] A load keeps nothing for the next load.** `CastMembers.expand` makes a fresh `ExpandMemos` each time it runs (`let memos = ExpandMemos()`), and nothing in `Sources/LivenKit` holds expansion work, parsed formulas or built shapes past one `loadDrawing`. The process-wide tables are the Bingo symbol table alone. So the app's open, each committed edit, each undo and each drag preview is a whole load [F01], however little changed. **(verified, by reading and by search)**

**[F05] Within one load, repeated work is already shared.** Uses that give an entry the same params share its work (`MadeKey`), a member's `bingo` block is parsed once as a `Bingo.Template` and filled per use, and `let`s that cannot change are worked out once (`KeptLets.swift`). The first brief's [B11] asked for "parsed once per distinct text" and "kept across loads"; the first is done within a load, the second not at all. **(verified, by reading)**

**[F06] The GPU store of kept geometry is also per load.** `Scene` owns its `PaintStore` (`let paintStore = PaintStore()` in `Scene.swift`), so the first picture after any edit is a cold paint: 109 to 186 ms on this movie against 8.3 ms warm, by `spikes/gpu-painter/README.md`'s readings. **(verified, by reading; the timings are that record's)**

**[F07] Export already goes through the GPU painter when it is the painter, and is 20 times faster for it.** `writeMovie` asks `drawing.image(at:panels:)`, which paints in Metal when `Painter.current == .gpu`. `time liven render … --movie … --painter gpu` takes 10.0 s for the 301 frames, of which the load is 5.3 s [F01], so about 4.7 s of export, some 16 ms a frame. The same export under Core Graphics takes 106.3 s. **(verified)**

**[F08] The export's frame loop is one thread, with two copies of every frame.** `writeMovie(width:height:fps:…)` in `Sources/LivenKit/Output.swift` paints frame `n`, reads it back from the GPU as a `CGImage`, then draws that image with Core Graphics into a pixel buffer from the writer's pool (`lay`), then appends it; nothing for frame `n + 1` begins until then. Where the 16 ms goes between painting, the two copies and the encoder was not measured: a `sample` taken for it caught only the load. **(verified, by reading; the split is not measured)**

**[F09] The GPU painter is not the default.** `Painter.named(in:)` falls back to Core Graphics, and so does `Settings.painter`. An export from the app or the command is the 106 s one unless the painter was chosen. `spikes/gpu-painter/README.md` names the one change that flips it, once its sheets are accepted. **(verified, by reading)**

---

## Decisions {#decisions}

**[B01] The workers stop waiting on one another first.** Before any memory across loads, the expansion's shared memos are made so that a lookup or a keep by one worker does not hold up the others: no hashing of a key under a lock, and no single lock over every memo [F02]. How (a key that carries its hash, locks by stripe, a worker's own memos merged in entry order, or a table read without locking) is the implementer's choice from a measurement; the bar is that waiting on a mutex falls from about 60% of the workers' time to under 5%, by the same `sample`. It comes first because it is the largest single cost [F01, F03], it is contained in one file, and the memory of [B02] would otherwise be built on the contended structure. The result must still be what one thread gives, which the existing one-worker-against-many tests hold.

**[B02] A load is handed the memory of the load before it.** The caller of `loadDrawing` may pass a load memory, an object it owns, and gets it back filled. It holds each cast member entry's expansion work by everything that work reads: the member's text and form, the beats, the params' values (today's `MadeKey`) and whatever else of the movie's context an entry reads, which [Open Questions](#open-questions) names. A load with a memory looks each entry up before doing its work, so an edit to one use re-expands that use and takes the rest as kept. Keys are of content, so nothing is ever invalidated: a changed member file is simply a key nobody has. This is the first brief's [B11], with one thing settled that it left open: the memory is the caller's object, not a table of the process. A document owns its own, a preview load reads the document's, and the command and the tests pass none, so memory dies with the window and no state hides in the engine.

**[B03] The memory is bounded by the movie.** After each load, what the load did not read is dropped, so the memory holds one movie's worth of work and a long editing session does not grow it. Nothing is written to disk.

**[B04] A load with a memory gives the same movie as a load without.** This is the first brief's [B02] said of loading: the memory is a shortcut to the same result, never a different one. A test holds it, over every example and the target movie: load cold, edit one thing, load warm with the first load's memory and cold with none, and compare the two movies' frames and layouts. Every kept thing is tested this way, and a thing that cannot be shown equal is not kept.

**[B05] The memory reaches as far past the expansion as the measurement says.** With the expansion kept, what is left of an edit's load is the serial rest: building the shapes, the sweep and the remainder of `Scene.init` [F03], about half of today's 5.3 s. Building the shapes is the next to go, kept with the entry that made them where a built shape can be shared safely, or else built on the workers. The sweep and the remainder are taken in order of what a fresh sample shows after each step, until the targets of [B07] are met or what remains cannot be kept under [B04].

**[B06] Export loses its spare copies only where a measurement finds them.** Export through the GPU painter exists [F07], so the first brief's [B14] is mostly landed. What is left is the serial loop and its two copies [F08]. The first act is a `sample` of the frame loop alone; if the copies or the wait between frames are a real share, the frame is painted into the writer's own pixel buffer and the frames ahead are prepared while the encoder works, and if the encoder is the bound, export is left as it is and the brief says so. The files written are held by the existing export tests and `./check-looks`; the bytes of a frame may differ, by the first brief's [B01].

**[B07] The targets, and a command that reads them.** `liven timing` gains a reading of the load: cold, and warm again after one use's param is changed, so each target is a number anyone can read and not a `sample` session.

| Gesture | Now | Target |
|---|---|---|
| Load, cold (open) | 5.3 s wall, 13.4 s processor | under 1.5 s |
| Load after an edit of one use | 5.3 s | well under 1 s |
| Workers' time waiting on a lock in the expansion | about 60% | under 5% |
| Export of the 301 frames, GPU painter, after the load | 4.7 s | no slower; faster only if [B06] finds the copies |

The cold target is the first brief's and may prove out of reach with a quarter of the load in small serial pieces [F03]; the arc reports the number it reaches and what stands in the way.

---

## Open Questions {#open-questions}

- **What an entry's work reads beyond its `MadeKey`.** The key today is enough inside one load, where the style, the catalogs of moves and behaviors, the shared Bingo files, the data lists, the frame's size and the referred files are the same for every use. Across loads any of them can change, and the memory's key must hold each one an entry reads [B02]. Reading `CastMembers.expand` and what `SourceEvent` records settles the list; an entry whose reads cannot be listed is not kept.
- **Whether kept work can be shared between two live movies.** A kept `Bingo.Scope` carries a token (`FrameLets`) that `FrameLetMemo` keys by identity, and after an edit the old drawing and the new one are both alive, painted on different threads. Whether sharing a scope, or a built shape, between them is safe decides how much of [B02] and [B05] is a lookup and how much must be copied. Reading `KeptLets.swift`, `MomentMemo.swift` and the shape types settles it.
- **Where the export's 16 ms a frame goes** [F08]. The sample of [B06] settles it, and with it whether export changes at all.

---

## Non-goals {#non-goals}

- **Making the GPU painter the default, and removing Core Graphics.** The first is the one change `spikes/gpu-painter/README.md` names, waiting on the user's acceptance of its sheets; the second is the first brief's Exit item 6. Until the default flips, the fast export of [F07] is there only when the painter is chosen [F09].
- **Keeping the GPU's geometry across loads.** The cold paint after every edit is real [F06], and it is the same idea as [B02] applied to `PaintStore`, but it hangs on matching a kept thing in the new movie to its triangles from the old, which is its own design. It is named here so it is not lost, and it wants a brief of its own.
- **A cache on disk.** A second launch would open faster, and a stale or damaged cache would give a wrong movie with nothing on screen to say why. Memory in the document only [B02, B03].
- **A table of the process.** Global memory was the first brief's wording ("kept across loads") read the easy way; it would outlive its window, grow without a bound and be shared by every test in a run [B02].
- **Changing the movie.** As in the first brief: the target movie is not shrunk or rewritten to load faster.
- **Byte-identical frames, SwiftUI, Python, anything fetched to build.** The standing rules.

---

## Exit {#exit}

**An arc, `load-memory-export`.** The order is settled by what each step rests on:

1. The expansion's memos without the one lock [B01], measured by `sample` before and after, with the load reading added to `liven timing` [B07] so every later step has its number.
2. The two readings that decide the memory's shape: what an entry reads, and what can be shared between two live movies.
3. The load memory in the engine [B02, B03], with the cold-against-warm test [B04], then the app's document holding one and handing it to its loads and its previews.
4. The serial rest, shapes first, by what the sample shows [B05].
5. The export's frame loop sampled, and changed only if the sample says so [B06].

Checked throughout by `swift test` and `./check-looks`, and at the end by the table of [B07] read from `liven timing` on the target movie.

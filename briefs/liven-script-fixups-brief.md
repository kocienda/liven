<!-- tug-brief: 1dffeceb -->
# Script fixups: exports that skip a shot, and long rewrites that remove shots

**Purpose:** Two ways the Script's work can do the wrong thing without telling the user: four exports write a scene with a broken cut as if nothing were wrong, and pasting a long revised script can remove every shot in the rewritten stretch and throw away the take's times there. A third, the same word comparison written twice, is what would let the second come back.

---

## Purpose {#purpose}

The audit of the Script arc (`liven-script-view`, joined as `d25a00e`) found the work sound, with three fixups worth making before moving on. The user asked for them briefed.

1. A scene whose cut was broken from outside now opens, with the broken shot holding no time. Export Shots and Export Folder refuse it; Export Movie, Export Frames, Export Frame and Export Stills do not, so they write a video with a shot silently missing.
2. A paste that rewrites a long stretch of a script, about 2,000 words or more on both sides, makes the word comparison give up. Every shot inside the stretch is then taken as emptied and removed, those with no sprites yet without the question; after a take, every heard time inside the stretch is dropped.
3. The comparison that gives up is written twice, once for the cuts and once for the words. Fixing one copy and not the other is the next bug.

---

## Evidence {#evidence}

**[F01] Four exports share one path, and it does not look at `broken`.** Export Movie, Export Frames and Export Stills go through `export(to:heading:counting:_:)`, and Export Frame calls the same `exportDrawing()` directly (`Sources/LivenApp/DocumentWindowController.swift`, `exportDrawing` at about line 2935). For a breakdown it redraws the scene with `SceneLoad.draw(file, with: doc.options, cards: false)`, which loads leniently, and returns the drawing whatever its shots' `broken` say. **(verified, read from the code)**

**[F02] Export Shots and Export Folder refuse a broken cut, each its own way.** `ExportShots.loader` loads leniently and throws the first shot's `broken` (`Sources/LivenAppCore/ExportShots.swift`); `FolderExport` loads with `lenient: false`, so the engine refuses the cue (`Sources/LivenKit/FolderExport.swift`). `liven render` and `liven check` load strictly too. **(verified)**

**[F03] A broken shot draws nothing.** Under `lenient`, `Breakdown.time` gives a broken shot zero length where the next timing shot starts (`Sources/LivenKit/Breakdown.swift`), and `frames(fps:count:)` gives every frame to the shot whose stretch holds it, so the shot's things are never drawn. A movie made from such a drawing is short a shot and says nothing. **(verified, from the code; not reproduced in the app)**

**[F04] The comparison gives up past 4,000,000 word pairs.** `ScriptEditing.carry` (`Sources/LivenAppCore/ScriptEditing.swift`) and `Narration.stretches` (`Sources/Underling/Alignment.swift`) trim the shared start and end, then pair the middle by a longest-common-subsequence table only where `n * m <= 4_000_000`. Past that, the whole middle is one change. **(verified)**

**[F05] Giving up empties shots and drops heard times.** In `carry`, a word in a change maps to the first new word of that change, marked `inside`; `ScriptEditing.follow` removes a shot whose start is `inside` and at or past the next shot's start, and asks first only where `BreakdownEditing.question(removing:in:)` gives a question, which it does only for shots holding sprites. In `Narration.revised`, a change's old words are dropped and its new words timed between its heard neighbors and marked `estimated`. So with one giant change, every shot inside it is removed, and every heard word inside it loses its time. Undo puts both back. **(verified, from the code; not reproduced at full size)**

**[F06] The limit is in reach.** The `vhome` script is 1,704 words. A paste of a revised draft of a script near 2,000 words, which rewrites from near its start to near its end, crosses 4,000,000 pairs. **(inference from the sizes; not measured on a real paste)**

**[F07] The two comparisons are the same code.** `carry`'s prefix and suffix trim, its table and its walk are line for line `stretches`'s; they differ only in what they return, `carry` a carried place per old word and `stretches` the changed ranges. Both compare words under `Narration.comparable`. **(verified)**

---

## Decisions {#decisions}

**[B01] Every export from the window refuses a scene with a broken cut, saying which shot and why.** `exportDrawing()` throws the first broken shot's message, as `ExportShots.loader` does, so all four exports through it refuse with the alert they already show for a drawing that fails. This is what the Script plan promised ("`liven check` and the export stay strict, so a broken scene is still never rendered by mistake"), and it makes the window's exports agree with Export Shots, Export Folder and `liven render`. The Stage keeps drawing the scene, since the lenient load exists so the user can fix the cut where they see it.

**[B02] The word comparison has no cutoff.** It is replaced by a diff whose memory stays linear and whose time stays bounded for any script Liven will hold (Myers' divide-and-conquer form is the expected choice), so a long rewrite is paired word for word like a short one. No size makes it give up, so there is no fallback that empties shots or drops heard times. A test holds it: a rewrite of a 5,000-word script that keeps some of its sentences keeps the shots that start on kept words and the heard times of kept words, under a generous time bound.

**[B03] The comparison is one function, in Underling, beside `Narration.comparable`.** It returns the pairs of equal words of two word lists; `carry` and `stretches` are each written over it, keeping only what they make of the pairs. Underling is where the narration's word rules live and LivenAppCore already imports it; Underling still knows nothing of Liven. The existing tests of both (`ScriptChangeTests`, `ScriptRevisionTests`, `ScriptPlacesTests`) stay as they are and must pass unchanged, since the pairs are the same for every input under the old limit.

**[B04] The three land together.** They are small, they touch the export path and the word comparison only, and fixing [B02] in one copy without [B03] is the drift this brief exists to stop. No engine change is needed, so the posted Shorts' frames cannot move; `./check-frames` is not part of this work.

---

## Non-goals {#non-goals}

- **Raising the limit.** A larger cutoff moves the cliff without removing it, and the memory of a full table grows with the square of the stretch.
- **Asking before removing a shot that holds nothing.** Removing an emptied shot with no sprites unasked is the Script's design ([B21] of the Script brief). The defect is shots being taken for emptied when they were not.
- **The other weaknesses the audit named:** the narrow race that can overwrite an outside script change, the reload on every typing pause, outside edits after a take going unmarked, the size of `DocumentWindowController`, the head that does not show the re-record mark, transcript keys that do not resolve symlinks, and the words file's several writers. Each is real and none is urgent; each would be its own brief.
- **Refusing to open a scene with a broken cut.** The lenient load is how the user fixes the cut in the Script; only the outputs are strict.

---

## Exit {#exit}

**An arc**, `liven-script-fixups`. Its work, in an order that keeps each change beside its test:

1. `exportDrawing()` refuses a broken shot, with a test over a copy of `Examples/breakdown.liven` whose cue names words not said ([B01]).
2. One word diff in Underling with no cutoff, and its test at a size past the old limit ([B02], [B03]).
3. `ScriptEditing.carry` and `Narration.stretches` rewritten over it, their existing tests unchanged and green, and one test of a long rewrite through `ScriptEditing.change` that keeps its shots and heard times ([B02], [B03]).

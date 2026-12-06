<!-- tug-brief: cbc7939d -->
# A union used as a clip, without building the union

**Purpose:** A moving picture of the hand in depth takes about 9 ms, and the GPU painter does not make it faster. A third of that is one silhouette, built again in every frame by thirty boolean operations, only so the hand's lines can be clipped to it.

---

## Purpose {#purpose}

Shown round 2's costs for the hand of `spikes/hand-in-depth/`, the user asked on 2026-12-05: "Are you using GPU drawing here? These times sound long to me. If you *are* using GPU drawing, we may need to do another optimization pass." The times were Core Graphics'. Timed under the GPU painter the same day, the moving hand was no faster. Told this was a second piece of engine work beside the load's (`briefs/liven-bingo-reads-brief.md`), the user said: "Write it!"

A figure carries two hands and a scene carries several figures, so a hand that costs 9 ms a picture by itself cannot play at 30 frames a second in company.

---

## Evidence {#evidence}

**[F01] The moving hand, under each painter.** — `liven timing spikes/hand-in-depth/turning.liven --frames … --painter cg|gpu`, release build, 632 × 700, one hand of 72 shapes turning, member at `10f882864c`. Core Graphics: 9.2 to 9.8 ms a picture. GPU: 8.5 to 13.4 ms, of which plan 3.4 to 3.8 ms, tessellate 1.2 ms, encode 0.7 to 0.9 ms, gpu 2.9 to 7.3 ms, readback 0.2 ms; 74 items, 11 draws, about 34,500 triangles, 33 clips in 9 pages. Two hands (`closing.liven`, 1248 × 700): 17.5 to 18.3 ms under Core Graphics, 15.8 to 17.2 ms under the GPU. **(verified)**

**[F02] The same hand with its clips taken out.** — A scratch copy of the member with every `clip = "sil"` line removed, the same movie. Core Graphics: 6.1 to 6.4 ms. GPU: plan 0.26 to 0.33 ms, tessellate 0.9 ms, encode 0.3 ms, gpu 3.0 to 6.8 ms; 4 draws, 5 clips in 2 pages. So the clips cost about 3 ms a picture under either painter, and under the GPU painter nearly all of it is in plan. **(verified)**

**[F03] The formulas are not the cost.** — With the clips out, the plan of a hand whose every shape moves by formula is 0.3 ms. About 200 `frame` formulas over a block of 102 definitions are worked out in that. **(verified, from [F02])**

**[F04] What the 3 ms is.** — `sil` is a `path` with `op = "union"` of 31 of the hand's shapes, drawn nowhere and named as the `clip` of the hand's 33 line shapes, so a line shows only over the hand. In each frame `Scene.posed` (`Sources/LivenKit/Scene.swift`, about line 2296) takes every operand's outline in the frame and hands them to `PathShape.combine` (`Sources/LivenKit/Shapes/Path.swift`, line 128), which folds them one at a time through `CGPath.normalized(using:)` and `CGPath.union(_:using:)`: thirty boolean operations on a growing outline. The result's box places the path and its outline is the clip. **(verified by reading; that the boolean operations are where the 3 ms goes is inferred from [F02] and not sampled)**

**[F05] A clip wants coverage, not an outline.** — What a clip needs of a union is where any operand covers. That is each operand filled by its own rule into one mask, which no boolean operation is needed for. The combined outline is needed only by something that reads it as an outline: a stroke, a `trace`, `along`, `heading`, `length`, a `radius` on the combined path, a further `op`, or the path painted itself. `sil` is read by none of them. **(reasoned from the code read in [F04]; not built)**

**[F06] The GPU's own time is unexplained.** — `gpu` is the time from `commit()` to `waitUntilCompleted()` (`Sources/LivenKit/GPU/MetalPainter.swift`, about line 1202). For this hand it is 3 to 7 ms with the clips and 3 to 7 ms without, for 34,500 triangles on a 632 × 700 picture, and it varies by more than a factor of two between neighboring frames. Whether that is the work, the wait for a command buffer in a command-line run, or something the Stage's surface path does not pay was not looked into. **(measured; cause unknown)**

**[F07] At rest the GPU painter is fast.** — `fist-three-views.liven`, three hands that do not move, warm: 2.4 to 4.0 ms under the GPU painter against 17.9 to 18.5 ms under Core Graphics. The kept triangles and clips do their work; the cost in [F01] is a moving hand's. **(verified)**

---

## Decisions {#decisions}

**[B01] This is engine work, and the hand keeps its lines.** The user approved the lines in round 2's review ("good as is"), and a line clipped to a silhouette is the plain way to write one. A drawing that is cheap to write and dear to draw is the engine's to fix.

**[B02] A union named only as a clip is not combined.** Where an `op = "union"` path is read in a frame only as a `clip`, the frame takes its operands' outlines as they stand and clips to their joint coverage; `PathShape.combine` is not called for it. What reads the path as an outline ([F05]) still gets the combined outline, built as today. This rules out a faster boolean routine as the fix: the work is not needed at all for the case that costs.

**[B03] Both painters get it.** The GPU painter is where the app is going and Core Graphics is still the default; [F02] shows the same 3 ms under each. The GPU painter paints the operands into the clip's page. How Core Graphics clips to a joint coverage with no combined outline is an open question below.

**[B04] The looks hold.** A clip by coverage and a clip by combined outline cover the same pixels up to the edge's antialiasing. `./check-looks` passes under both painters, by the rule that performance wins over pixel-perfect frames and a look must still look the same.

**[B05] The measure is the turning hand.** The arc is done when [F01]'s readings are taken before and after on the member at `10f882864c`, under both painters, and the moving hand's plan under the GPU painter is near [F02]'s 0.3 ms.

**[B06] The GPU's own time is looked into first and fixed only if it is the engine's.** [F06] is the larger share of what is left once the clip is cheap. The arc's first act is to find what the 3 to 7 ms is. If it is a cost of the command-line run that the Stage does not pay, the arc says so, with the Stage's own reading, and changes nothing. If it is the painter's, it is fixed here where small, and briefed apart where not.

**[B07] Nothing in the tree reads the spike.** The arc's test and its timing fixture are a movie of its own in the tests: a union of many moving shapes named as a clip by many others. The spike's member is used for the before and after readings by hand.

---

## Open Questions {#open-questions}

- **How Core Graphics clips to a joint coverage.** Adding every operand's subpaths to one path and clipping by the winding rule is right only where each operand is itself filled by winding and wound one way; an even-odd operand or two wound opposite ways would cut holes. A mask drawn once a frame is always right and may cost what it saves at a large frame. The arc measures both on the hand and takes the one that is right everywhere, with the fast path kept for the case it is right in.
- **Whether the 33 clips share one mask.** Thirty-three shapes name the same clip, and the GPU painter reports 33 clips in 9 pages. Whether one clip's coverage is painted once a picture and read by all, or once a clipped shape, is read off `LayerAtlas` and `ScenePlan` by the arc; if it is once a shape, sharing it is part of this work.
- **Where the path stands.** Today the combined outline's box gives the `op` path its place and size, and an empty result leaves it out of the frame. Uncombined, the box is the union of the operands' boxes, which is the same box for a union. The arc confirms nothing else reads the path's place in a way that differs.

---

## Non-goals {#non-goals}

- **The load.** `briefs/liven-bingo-reads-brief.md` is that arc.
- **`subtract`, `intersect` and `exclude`.** Only a union's coverage is its operands' joint coverage. The other three stay combined; no member pays for them today.
- **A faster or cached boolean union.** Rejected by [B02]. A cache keyed by the operands' outlines would miss on every frame of a moving hand.
- **Changing the hand** to draw its lines some other way, or dropping the lines below a size. Shedding by size is the spike's own question ([B10] of `briefs/liven-individual-up-close-brief.md`).
- **Fewer triangles.** 34,500 triangles for 74 small shapes may be more than the picture needs, but tessellation is 1.2 ms of 9 and is left alone unless [B06] finds it is the GPU's time.

---

## Exit {#exit}

**An arc**, `liven-union-clip`. Its first steps: take [F01]'s readings again and a sample of the plan, to confirm [F04]; find what the GPU's own time is ([B06]); write the fixture and its test ([B07]); teach a frame to hand a clip its union's operands uncombined, in the GPU painter and then in Core Graphics, settling the first two open questions as it goes ([B02], [B03]); take the after readings ([B05]); then `./check-tests` and `./check-looks` under both painters ([B04]).

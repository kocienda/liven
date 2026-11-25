# Liven Bingo outlines: a formula reads a point and a direction along a shape's outline

**Purpose:** The engine can measure any outline along its length, and a move can ride one, but a formula cannot. A thing that orbits, follows a track at a speed of its own, or sits a fixed share of the way along a line has to be written as a move or as trigonometry.

---

## Purpose {#purpose}

The outline this arc comes from asked for "riding an outline: `along('name', f)` and its direction. `PathMeasure` already measures outlines; Bingo cannot read it." It is the fourth of six arcs sketched on 2026-11-24. It depends on none of the others, though a rounded outline (`liven-corners-brief.md`) is one more thing worth riding.

---

## Evidence {#evidence}

**[F01] `PathMeasure` gives a point and an angle at a distance.** `PathMeasure.locate(_ distance:)` returns `(point, angle)` for an outline measured along its length, and `direction` gives a piece's heading (`Sources/LivenKit/PathMeasure.swift` lines 125, 147). **(verified)**

**[F02] Bingo has no function that reads an outline.** `Bingo.functions` holds the point functions, `rand`, `noise`, `ease` and the list functions; the readers `at`, `size`, `tilt`, `land`, `leave`, `vel`, `hit` and `overlaps` are resolved in `FrameReads.swift`. None takes an outline. **(verified for `Bingo.functions`, lines 1405 to 1525; the reader list is from `CLAUDE.md`)**

**[F03] A reader names a thing in quotes, and a loop of reads is refused.** The readers take a quoted name [`Bingo.swift` line 706 on], and `FrameReads.swift` refuses a loop when the scene is read (line 287 is its walk over the `frame` keys). **(verified that both exist; the refusal's wording was not read)**

**[F04] Many kinds give an outline.** `path`, `rect`, `disc`, `text` and the four figure kinds are `Outlined`; a text's outline is its glyphs' contours in reading order (`CLAUDE.md`, the engine's layout). A move's `along` already rides a named outline. **(from `CLAUDE.md`, not re-read in the code)**

---

## Decisions {#decisions}

**[B01] Three readers.** `along('name', f)` is the point `f` of the way along the named thing's outline. `heading('name', f)` is the outline's direction there, in degrees, 0 to the right and 90 down, the convention `angle` uses. `length('name')` is the outline's length in px. With these a formula rides a track (`at = "= along('track', t / 4)"`), turns to face along it (`tilt = "= heading('track', t / 4)"`), and moves at a speed in px a second (`t * 120 / length('track')`).

**[B02] `f` is a share of the whole length.** On a closed outline it wraps, so `along('ring', t)` orbits once a second for good. On an open one it is held from 0 to 1, so a rider stops at the end. Several subpaths are measured end to end in the order written, as a `draw` reveals them.

**[B03] The point is where `at('name')` would put it.** It is given in the same space the reader `at` answers in, so `along` and `at` can be mixed in one formula without a conversion. The outline read is the thing's outline as it stands in that frame: placed, sized, tilted, morphed and rounded.

**[B04] They are readers, with the readers' rules.** They may be written wherever `at('name')` may, they take a copy's number as the other readers do, `ago` and `at_time` look through them at another moment, and a clock above the reader or the read is handled as it is for `at`. A thing whose outline is read by a thing it reads is a loop, refused when the scene is read [F03].

**[B05] A name that gives no outline is refused**, saying which kinds do [F04]. A group and a prop's use have none; a shape inside a prop is named `<use>/<id>`.

**[B06] A built-in behavior, `ride`, is written on them.** Its params are the `thing` whose outline it rides, a `speed` in px a second or a `turns` a second, a `start` share and whether to `face` along the line. It is a behavior file as text in `BuiltInBehaviors.swift` like the eleven there, so `liven behaviors`, the `!` completion and the assistant's instructions carry it with no further work.

**[B07] The seeing is already there.** A thing moved by a `frame` formula gets its course among the guides and a graph lane on the timeline; a rider gets both. `liven bingo` lists the three readers, and `docs/liven.md` documents them with the three formulas of [B01].

**[B08] The posted Shorts' frames do not move.** `./check-frames` must print `1149 frames, 0 differ`.

---

## Calls you have not seen {#unseen-calls}

- `length('name')` is a third reader beyond the two the sketch named [B01]; without it a formula cannot ride at a speed in px. To drop it, strike it there.
- A closed outline wraps and an open one holds [B02]; to make an open one wrap or bounce, change it there. A formula can already do either with `fract` or `mod`.
- The built-in behavior `ride` [B06] makes the count of built-ins twelve; to keep this arc to the readers, strike [B06].
- The function is named `heading`, not `angle`, because `angle(p)` already takes a point.

---

## Open Questions {#open-questions}

- Which space `at('name')` answers in was not read [B03]. The decision is that `along` matches it, whatever it is; the arc reads `FrameReads.swift` and follows.

---

## Non-goals {#non-goals}

- **The nearest point on an outline to a point.** Useful for snapping and collisions; not asked for.
- **An outline as a physics wall.** `collide` has its own walls and pushers.
- **Reading an outline's bounds or area.** `size('name')` gives the box.
- **Changing a move's `along`.** It stays as it is; this adds the formula's way.

---

## Exit {#exit}

An arc. First the three readers resolved in `FrameReads.swift` over `PathMeasure`, tested on a line, a circle and a two-subpath path through `liven bingo --eval --scene`. Then the rules of [B04]: copies, `ago`, clocks and the loop refusal. Then `ride`, an example scene with a rider on a closed track and one on an open line, the listing and the reference, and `./check-frames`.

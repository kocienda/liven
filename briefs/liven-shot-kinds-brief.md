<!-- tug-brief: de92dfad -->
# More shot kinds: picture in picture, footage, and a top and bottom split

**Purpose:** A breakdown can say a shot is the speaker, a full scene, half of each, or an overlay. Videos are cut in more ways than that, and the breakdown cannot yet say them.

---

## Purpose {#purpose}

The user asked for two things: "We need a PiP shot type in the Breakdown" and "What other shot types do we need in the Breakdown?"

The answer settled in conversation: picture in picture, footage from elsewhere, and a split that divides a vertical frame top and bottom; a lower third needs no kind.

---

## Evidence {#evidence}

**[F01] A shot is one of four kinds** — `Breakdown.Kind` in `Sources/LivenKit/Breakdown.swift`: `camera`, `scene`, `split`, `overlay`. Under a voice-over only `scene` is allowed. **(verified)**

**[F02] A split's side is `left` or `right`, and the code assumes halves of the width** — `Breakdown.Side`; the shot's group is placed at `[width / 2, 0]` for the right side (`Breakdown.swift`, where the shots' things are lifted), and `Scene.paintGround` clips to `splitHalf(shot)` and draws the camera's card in the other half. **(verified)**

**[F03] An overlay's scrim already takes an opacity of 0** — `Breakdown.readScrim` accepts `opacity` from 0 to 1, per shot or for the whole video. So a lower third, content over the speaker with nothing dimmed, can be written today as an overlay with `scrim = { opacity = 0 }`. **(verified in the reader; not drawn to confirm)**

**[F04] The shots' export refuses H.264 where a movie must be transparent** — `ShotExport` in `Sources/LivenKit/ShotExport.swift` refuses H.264 for a split or an overlay, writes no movie for a camera shot, and the shot list (`ShotList`) and the animatic (`Animatic`) each say a shot's kind. **(verified)**

**[F05] `shape` is already a key of a shot** — `Breakdown.shotKeys` holds `shape` for the shot's list of shapes, so a new key cannot take that name. **(verified)**

**[F06] The kinds are spelled in many places** — the engine's reader and `paintGround` and `paintCard`, `ShotExport`, `ShotList`, `Animatic`, `Breakdown.listing()` and `summaryLine`; in the app `BreakdownList`, `BreakdownEditing`, `BreakdownPanel`'s kind field, `TimelineShots`, `ScriptHeads`, `ShapeList` (which refuses a camera shot as a place for a new thing), the instructions `breakingDown` and `shotWorking` in `ClaudeCode`, and `docs/liven.md`. **(verified by search for the kinds; each use was not read)**

---

## Decisions {#decisions}

**[B01] A new kind, `pip`: the scene fills the frame and the camera stands in a small window.** The shot's things are drawn at the full frame on the style's ground, as a `scene`'s are. The window is where the editor lays the speaker; Liven draws the camera's card there on the Stage and in the animatic, and nothing there in the shot's movie.

**[B02] A `pip`'s window is set by three keys, each with a default.** `corner`: `"bottom-right"` (the default), `"bottom-left"`, `"top-right"` or `"top-left"`. `inset`: the window's height as a share of the frame's, 0.1 to 0.5, default 0.3; its width keeps the frame's proportions. `window`: `"rect"` (the default, with rounded corners) or `"disc"`, a circle of that height. The window stands in from the frame's edges by a fixed share of the frame's height. `[breakdown]` may give the three for the whole video, a shot's own winning, as `side` and `scrim` do. The name `shape` is taken ([F05]). Each key is refused on a shot of another kind.

**[B03] A `pip`'s movie is the whole scene, opaque, and the shot list gives the window's box.** The editor lays the speaker over it, so nothing needs to be transparent and H.264 is allowed ([F04]). `shots.md` and `shots.json` carry the window's box in pixels and its form, which is all the editor needs to place the speaker.

**[B04] A new kind, `footage`: a stretch covered by film from elsewhere.** B-roll or a screen recording. Liven draws nothing, as for a `camera` shot: no movie, a card on the Stage and in the animatic that says Footage with the shot's note, and a row in the shot list. It holds no things, and is refused as a place for a new thing as a camera shot is. It is allowed under a voice-over as well as to camera, since a voice-over video is where B-roll is most used.

**[B05] A split's `side` also takes `"top"` and `"bottom"`.** The scene takes that half of the frame's height and the camera the other, for a vertical frame. A key, not a kind: everything else about a split holds, with the half worked out from the side in one place ([F02]). The shot's own space is its half, as now.

**[B06] A lower third is an overlay with a clear scrim, and needs no kind.** It can be written today ([F03]). The work is to say so in `docs/liven.md` and in the breaking-down instructions, and to give the Breakdown tab's row for an overlay a Scrim field (its opacity) so it can be set without typing the file.

**[B07] The Breakdown tab offers each new kind and its keys as fields.** The kind field lists six kinds; a `pip`'s row shows its corner, inset and window, a split's side lists four, an overlay's shows its scrim. Each edit is one undo step, as the row's other fields are.

**[B08] The assistant is told the new kinds in the same words through both connections.** `breakingDown` says when each is the right cut; `shotWorking` says how a thing is drawn in a `pip` (the full frame, keeping clear of the window) and that a `footage` shot holds nothing.

---

## Open Questions {#open-questions}

- **Should a `pip`'s window be drawn in the movie at all, as a border or a shadow under where the speaker goes?** Decided no for now ([B01]); a style may want a frame round the speaker later, and that is a separate piece of work.

---

## Non-goals {#non-goals}

- **The scene in the small window over the speaker.** That is an overlay whose content is small; no kind is needed.
- **A `title` or `card` kind.** A title or an end card is a `scene` with a `length`, which already adds its own time.
- **A `cutaway` kind.** A cutaway is a `scene`.
- **Separate `b-roll` and `screen` kinds.** Liven draws neither, so one kind with a note says both.
- **Importing or playing the footage itself.** Liven marks where it goes and no more.

---

## Exit {#exit}

**An arc.** The work in the order it leans: the engine's reader, with the two kinds, the four sides, the `pip` keys and their refusals; the ground, the cards and the split's half for each; the export, the shot list with a `pip`'s box, the animatic, and `liven breakdown`'s and `liven check`'s lines; then the app, the Breakdown tab's fields, the Score's and the Script's shot heads, and where a new thing may go; the two instructions; an example in `Examples/` and `docs/liven.md`. The posted Shorts hold no breakdown, so `./check-frames` must still print `1149 frames, 0 differ`.

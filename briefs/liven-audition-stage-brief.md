<!-- tug-brief: f2bbfd03 -->
# The Audition's stage

**Purpose:** A gesture or pose played in the Audition is shown only in a small tile, and the member shrinks the moment it starts. The Audition should show a member large, play every motion large and at a steady size, and keep the ladder of sizes out of the way until it is asked for.

---

## Purpose {#purpose}

The user, after the pose buttons landed (`4dfcb277a4`): "when I play these poses, I'm only seeing it in the really pretty small rendering. On the left. And what's more, when I initiate one of these actions, the preview shrinks down a little bit. This is no good. I need to be able to see and evaluate these actions at a larger size." And: "I don't really need to see all of the sizes of the updated cast member … just make it so that if I want to see all of the sizes that I can, but that mostly I'm dealing with larger sizes as I'm auditioning the cast member."

---

## Evidence {#evidence}

**[F01] Plays are shown in the Full tile, which is drawn at the slider's size and is often smaller than the 240 px rung beside it.** `AuditionPane.height(of:)` draws `.full` at `size` (the slider, `AuditionPane.sizes` 96…360), each rung of the ladder at its own height, and a pose at 60% of `size`; `play(_:of:)` draws its frames at the same `size` and `showPlaying` puts them in each half's full-form tile. In the user's screenshot the Full tile is visibly smaller than the 240 px tile. **(verified, read from `Sources/LivenApp/AuditionPane.swift`)**

**[F02] A play is drawn in a frame of its own, so the member is scaled down when it starts.** `loadDrawing(castMember:)` fits its frame to the member as it stands: at rest for the still and for a gesture, and for a pose visited (`visit:`) to rest and the held pose together (`Visit.held`). The pane then draws every image `points` tall whatever the frame's height (`AuditionPane.image(of:at:points:take:scale:)`), so a taller frame draws a smaller member. That is the shrink. **(verified, read from `Sources/LivenKit/CastMemberDrawing.swift` and the pane)**

**[F03] A gesture's frame is fitted to rest only, so a gesture that travels can leave it.** The fit samples the probe at `t = 0` (and at `Visit.held` for a visit); a gesture's later frames are not measured, and `walk` takes a stride to the right. Inferred from the code, not seen on screen; drawing `walk` on the king or the adult at its last frame would confirm it.

**[F04] Each half draws the full form, the whole ladder and every pose in one flowing row of tiles.** `AuditionTakes.takes(in:)` gives `[.full] + ladder + poses`; `AuditionHalfView` lays them left to right. For a rigged person that is seven or more tiles a half, most of them small. **(verified, read from the code and the screenshot)**

---

## Decisions {#decisions}

**[B01] Each row is built round one large stage.** The stage is the member's full form drawn at the slider's size. Where the member has changed it shows Before and Now side by side at the same size, and where it has not, one picture. The slider's range moves up (about 240–720 pt, default about 480) since the stage is now the thing being judged, and the row grows with it. This is what the user asked for: the member mostly seen large.

**[B02] Every play runs on the stage, in both halves at once.** A gesture's button and a pose's button play there and nowhere else. The small tiles never animate.

**[B03] Every picture of a member is drawn in one fixed frame.** The engine works out one box per member that holds it at rest, in every pose held, and through every frame of every gesture, and the stage's still, a pose shown on it and every play are drawn in that box. The member is then the same size still and moving, nothing shrinks when a button is pressed ([F02]), and a travelling gesture stays in view ([F03]). The box belongs to the engine's cast-member drawing (beside `loadDrawing(castMember:)`'s fit), not to the pane, so the cast member document and `liven still` on a member can use it too.

**[B04] Poses are a strip of small pictures under the stage, and a click shows a pose on the stage.** The pose is shown held still, in the fixed frame. A pose's button in the head still plays rest → pose → rest. When a play ends, the stage returns to what it showed before: rest, or the pose clicked.

**[B05] The ladder of sizes is folded under a "Sizes" disclosure, closed by default, its state kept for every window.** When open it shows 240, 96, 48 and 24 px for both halves together, so Before and Now can be compared at each size. One disclosure for both halves is simpler than a Now-only ladder, and the user said only that the sizes should be there when wanted.

**[B06] Nothing else about the Audition changes.** Keep, Discard, Keep All, Discard All, the ground, the roster, the watching of files, refusals shown dimmed with `liven check`'s message, and the picture a prompt carries all work as they do now. The prompt's picture is of the rows as laid out, so it becomes a picture of the stages.

---

## Open Questions {#open-questions}

- The stage's default size and the slider's range are given as about 240–720, default 480. The right numbers depend on how a row reads at the window's usual width with two halves side by side; settle them by eye when the stage is first drawn.

---

## Non-goals {#non-goals}

- **A loop toggle or a scrubber for a play.** Both would help judge a motion, but they were left out of this pass; a play runs once and returns.
- **A ladder of Now's sizes alone.** Considered and set aside for one disclosure over both halves ([B05]).
- **Drawing plays in the small tiles or the ladder.** Every motion is judged on the stage ([B02]).

---

## Exit {#exit}

An arc. A likely first shape: the engine's fixed frame for a member, at rest, every pose and every gesture, with a test that a gesture's frames and a pose's held frame all draw the member at one scale; then the row's layout as stage, pose strip and folded Sizes, with `AuditionTakes` saying which takes the stage, the strip and the ladder each hold, and its tests; then the slider's new range and the play wired to the stage.

<!-- tug-brief: d552bab0 -->
# The Storyboard

**Purpose:** Give Liven a Storyboard: a way to look at a script, its breakdown and the Score, markers and all, in graphical form, with the boards drawn by Liven itself. It is interactive and informative, and part of the design process rather than an export at the end of it.

---

## Purpose {#purpose}

The user asked for "a new *Storyboard* feature that allows me to look at a script, its breakdown, and the score (with markers etc.) in graphical form. We can use liven to draw the boards! Interactive, informative, part of the design process."

Today a video is seen whole in three places, none of them a picture: the Breakdown tab lists the shots as rows of fields, the Script shows the shots as heads over their words, and the Score shows them as stretches of time. The Stage shows a picture, but of one moment. Nothing shows every shot's picture at once beside its words and its timing.

---

## Evidence {#evidence}

**[F01] Everything a board shows is already known to the engine.** `Breakdown` (`Sources/LivenKit/Breakdown.swift`) gives each shot's kind, note, start and length on the video's time; `NarrationWords` (`Sources/LivenKit/Narration.swift`) gives the words spoken in a stretch; `SceneSchedule` (`Sources/LivenKit/Schedule.swift`) gives the markers and each thing's arrival and leave; a `Drawing` draws any frame at any time. No one model gathers the four. **(verified, by reading the files and the project's layout notes)**

**[F02] The engine already lays out sheets of many pictures.** `CastSheet` (`Sources/LivenKit/CastSheet.swift`) and `StripSheet` (`Sources/LivenKit/Strip.swift`) each draw a labeled grid as one picture, and the command prints them as `liven sheet` and `liven still --strip`. **(verified)**

**[F03] A shot's table takes a fixed list of keys.** `Breakdown.shotKeys` is `kind`, `note`, `cue`, `on`, `edge`, `nth`, `length`, `side`, `scrim`, `shape`, `group`, and a key outside it is refused when the scene is read. A new key on a shot has to be added there. **(verified, `Sources/LivenKit/Breakdown.swift` line 140)**

**[F04] The scene has two editors and one switch between them.** The Editor Header (`Sources/LivenApp/EditorHeader.swift`) holds Stage | Script, up for every scene (`StateChoice.headed`), and the Script is a window part with its own key, ⌘0, beside Stage's ⌘1 (`Sources/LivenAppCore/WindowParts.swift`). **(verified)**

**[F05] Every edit a board would make already has an edit path.** `BreakdownEditing` (`Sources/LivenAppCore/BreakdownEditing.swift`) holds `setNote`, `move`, `split` at a word, `rename`, `add` and `remove`, each one undo step, and `BreakdownList` gives each shot its stage: proposed, drawn or timed. **(verified)**

**[F06] A shot's last frame is often not its best.** In `Examples/breakdown.liven` the title and the thought leave on `cut`, so the frame at a shot's end can be half empty. This is read from the example's description, not measured frame by frame; drawing each shot's last frame would confirm it.

**[F07] The app already draws a grid of engine pictures off the main thread.** The Cast panel is a collection view whose cells fill the width, with a thumbnail size slider at its foot (`CastGrid`, `LibraryPictures`), and `Playback` holds Play and Loop inside one shot's frames for Play Shot Only. **(verified, from the layout notes)**

---

## Decisions {#decisions}

**[B01] The Storyboard is a third editor, beside the Stage and the Script.** The Editor Header's switch becomes Stage | Script | Storyboard, and the Window menu gains Storyboard. It shares the selection and the playhead with the other two, which a window of its own would not do as simply. The Score stays under the grid, as it does under the Stage and the Script.

**[B02] A storyboard needs a breakdown.** The Storyboard is offered only for a scene with a breakdown. A scene with none has no shots to board; boards from markers and named stills were considered and are not wanted.

**[B03] The grid is even, one board per shot, in reading order.** Every panel is the same size whatever its shot's length, with a size slider at the foot as the Cast has. Panels whose widths follow their lengths would repeat what the Score already shows.

**[B04] A board is a head, a picture, a length bar and a caption.** The head is the shot's number, kind, name and stage. The picture is the scene drawn by the engine at the shot's board frame. The caption is the words spoken across the shot's stretch and the shot's note.

**[B05] The length bar carries the timing the even grid gives up.** Each bar is drawn against the longest shot's length, so bars compare down the grid. It has a tick for each marker in the shot, the pin where the board frame is (hollow at the default, solid when pinned), and the length written at its right end.

**[B06] The default board frame is the fullest frame, not the last.** In order: the moment the last thing in the shot has landed, provided nothing has started to leave; else the frame just before the first thing leaves; else the last frame. A camera shot shows its card. The rule rests on [F06] and is read from the schedule's arrivals and leaves [F01]. It is a default only, since the user's words were that the right frame is a tough question and must be retargetable.

**[B07] The board frame is retargeted by a pin, written as one `board` key in the shot's table.** A click on the length bar pins the frame there, the pin drags, Score ▸ Set Board Frame at Playhead does the same from the Stage, and removing the pin restores the default. The key is a marker's name when the pin snaps to a marker, so the board follows the marker when the take is retimed, and otherwise seconds in the shot's own time. It lives in the shot's table so it travels with the shot through a move, a rename or a split, and `Breakdown.shotKeys` gains it [F03]. The engine reads the key and draws nothing differently for it.

**[B08] One board per shot to start.** `board` takes one value. A list, for a long shot that wants two or three boards, is a later extension and the key is named so it can grow into one.

**[B09] A board holds no data of its own.** Every edit made on a board writes the scene file through the edit paths the Breakdown tab and the Script already use [F05], each one undo step.

**[B10] Edits in place start with the note alone.** The note is the part read on a board. Name, kind and length stay in the Breakdown tab.

**[B11] The other gestures on a board.** A click selects the shot everywhere (Breakdown tab, Score, Script) and moves the playhead to it. A double-click opens the Stage at that shot. Moving the pointer across a picture scrubs the shot, with a hairline following on its length bar. Space plays the shot only. Dragging a board moves the shot. A click between two words of a caption splits the shot there.

**[B12] The engine holds one Storyboard model, and draws it as a sheet too.** The model is the list of boards with each one's time, shot, caption, markers and board frame, the default rule of [B06] and the reading of the `board` key. The sheet lays the boards out as one picture as `CastSheet` and `StripSheet` do [F02], which gives `liven storyboard <scene>` and File ▸ Export Storyboard…. In the app each panel's picture is an engine frame drawn off the main thread and cached, as the Cast's are [F07].

**[B13] No posted frame moves.** The work adds a model, a key the engine does not draw from, a command and an editor. `./check-frames` must still print `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **What a broken shot's board shows.** Under the Stage's lenient load a cued shot whose cue lands on no word is carried with its reason. Its board presumably shows that reason in the picture's place, but this was not discussed.
- **What a `board` that names a marker no longer there does.** Refused when the scene is read, as other bad keys are, or the default with a note in `liven check`. The second is gentler on a file mid-edit; not discussed.
- **The Storyboard's key in the Window menu.** Script is ⌘0 and Stage ⌘1; which key Storyboard takes was not settled.

---

## Non-goals {#non-goals}

- **Roughs.** A still the assistant draws for a proposed shot, so the video can be judged as boards before anything is animated. Wanted, and explicitly later.
- **The assistant's view.** `liven storyboard` in the Claude Code allowlist and a matching API tool, so the assistant sees the whole video in one look. Later, after the sheet exists.
- **A storyboard for a scene with no breakdown.** Rejected by [B02].
- **Panels to scale.** Rejected by [B03]; the length bar carries the timing.
- **A window of its own.** Rejected by [B01].
- **More than one board a shot.** Later, by [B08].
- **Editing name, kind or length on a board.** Not to start, by [B10].
- **Opening a shot into a board per marker.** Floated in the first sketch and not carried into the second; the marker ticks on the length bar and the pin's snap to a marker stand in for it.

---

## Exit {#exit}

An arc, or more likely three in order, each usable without the next:

1. **Engine and command.** The Storyboard model, the default frame rule, the `board` key in a shot's table with its refusals, the sheet, `liven storyboard`, and the reference's words for the key in `docs/liven.md`. Tested on `Examples/breakdown.liven`. The frame gate holds.
2. **The editor, read-only.** The third switch in the Editor Header and its Window menu item, offered only for a breakdown; the grid with its heads, pictures, length bars and captions; the size slider; selection and playhead in step with the Breakdown tab, the Score and the Script; File ▸ Export Storyboard….
3. **Interaction.** Scrub, the pin and Set Board Frame at Playhead, the note edited in place, drag to move a shot, a click in a caption to split, double-click to the Stage, Space to play the shot.

The first must land before the second, and the second before the third.

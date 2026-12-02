<!-- tug-brief: c4632081 -->
# The Storyboard board's scrubber

**Purpose:** The bar under each board in the Storyboard reads as nothing and does nothing useful. It should be the shot's own timeline: a knob at the frame the board shows, a drag that goes to a moment, and a readout of where you are.

---

## Purpose {#purpose}

The user, looking at a board while its shot played: "The timeline under the board is *useless*. Tiny fiddle bar that doesn't move, isn't selectable, tells me nothing." And before that: "Feels like the control should represent *just the time for that board*, not the whole project." The ask is that the bar be the length of the board's shot, and be a control you can read and use while playing and stopped.

---

## Evidence {#evidence}

**[F01] The big knob on the bar is the board-frame pin, not the playhead.** In `BoardView.draw` (`Sources/LivenApp/StoryboardPane.swift`) the only large mark is the pin dot at `bar.pin`, the board frame's own time; the playhead is drawn as an accent fill along the track. So while the shot plays, the one thing that looks like a knob stands still. **(verified, read from the code and seen in the user's screenshot of `telnet` playing)**

**[F02] The playhead's progress is all but invisible on a long shot.** The fill grows at the track's width over the shot's length: about 2 pt a second for the 86 s `telnet` shot on a 220 pt board. **(verified by arithmetic on the screenshot's board; not measured on screen)**

**[F03] A press or drag on the bar sets the board frame, never the playhead.** `BoardView.mouseDown` and `mouseDragged` turn a point on the bar into `StoryboardPin.board(atX:…)` and write it through `onPin`, the shot's `board` key. There is no way to go to a moment of the shot from its board. **(verified)**

**[F04] The only number on the bar is the shot's length, which never changes.** The label at the bar's right is `StoryboardSheet.length(board)`; nothing says where the picture or the playhead is in the shot. **(verified)**

**[F05] The bar already spans the shot's own time.** Since `286c536584`, `StoryboardListing.Board.bar(width:)` sets the model's `share` to 1, so the track is the shot from start to cut on every board, and markers and the pin stand at their share of it (`testABoardsBarIsItsOwnShotsTime`). The sheet that `liven storyboard` and Export Storyboard… write still draws each bar against the longest shot. **(verified)**

**[F06] Playing a board already runs through the window's Play.** The board's play button calls `playBoard` in `DocumentWindowController`, which selects the shot and plays it alone with its sound; the board shows the playhead's frames from the window's cache, and when the play stops it holds its last frame for `StoryboardPlay.hold` (1.5 s, restarted by a touch) before showing its board frame again. **(verified)**

**[F07] Hovering the picture scrubs it without moving the playhead.** `StoryboardPane.scrub` shows the frame under the pointer, the window's cached one or one drawn at the board's size, and draws a hairline on the bar; leaving the picture brings the board frame back. **(verified)**

---

## Decisions {#decisions}

**[B01] The bar is the shot's timeline, start to cut, on every board.** The whole track is the shot alone, whatever the other shots' lengths, as [F05] already lays it. The user asked for exactly this, twice. A comparison of shot lengths across the grid is not this control's job; the sheet keeps it.

**[B02] The knob is always the frame the board shows.** At rest it sits on the board frame; while playing it rides the playhead; while dragging it is under the pointer; during the hold it stays where the play stopped and then goes home with the picture. One mark answers "where in the shot is this picture", which is the question [F01] got wrong.

**[B03] The track is filled in the accent color from the shot's start up to the knob.** Progress then reads as a growing bar tied to the knob, not as a separate thin fill ([F02]).

**[B04] A press or drag anywhere on the track seeks, and seeking moves the window's playhead.** The Score, the Script's place and the sound follow, and the board shows the same frames the Stage would, as Play already does ([F06]). Release starts the hold, so a seek left alone returns to the board frame like a play does. The user confirmed this split.

**[B05] Hovering the picture still only glances.** The scrub of [F07] stays as it is and never moves the playhead: hover to glance, drag the track to go there. Confirmed by the user.

**[B06] The bar says where you are: elapsed time in the shot against its length.** A readout at the bar's right, for example `0:12.4 / 1:26.2`, counts with play and with a seek, and at rest gives the board frame's time in the shot. It replaces the static length label of [F04].

**[B07] The board frame becomes a small flag beside the track, set by dragging the flag or by Set as Board Frame.** The flag marks where the knob comes home: solid where the shot's `board` key pins it, hollow where Liven chose it, with the marker snap and the menu's Remove Board Frame as today. When the knob stands anywhere but the flag, a small Set as Board Frame button shows beside the readout, and the same item is in the board's context menu; it writes `board` as `StoryboardPin` writes it now. A press on the track no longer sets the pin, so the track has one meaning ([F03]).

**[B08] The bar is larger and easier to grab.** Its row grows from 18 pt to about 26 pt, the track to about 6 pt, and the knob is the one big handle. Markers are short notches under the track, each naming its marker on hover.

**[B09] Camera and footage boards keep the track and the readout, with no knob and no flag.** They have nothing to show in the board's picture and nothing to pin; their play button stays faint and dead as it is now.

---

## Non-goals {#non-goals}

- **Changing the Storyboard sheet's bars.** The exported sheet keeps drawing each shot's length against the longest shot's; it is a printed overview, not a control.
- **A track that only previews.** Considered and rejected: a drag on the track that never moved the playhead would leave no way to go to a moment from a board.
- **Setting the board frame by a press on the track.** Rejected: one strip with two meanings is what made the bar unusable ([F01], [F03]).
- **Changing how a board plays or how long it holds.** The play button, the window's Play and the 1.5 s hold of [F06] stay as they are.

---

## Exit {#exit}

An arc. The work is all in the Storyboard: `Sources/LivenApp/StoryboardPane.swift` for the bar's drawing and gestures, `Sources/LivenAppCore/StoryboardGrid.swift` for the bar's geometry, the knob's place and the readout's text (tested in `Tests/LivenAppTests/StoryboardGridTests.swift`), and `DocumentWindowController` for a seek that puts the playhead on a frame of the shot and starts the hold. A natural order is the geometry and the readout's text first, under tests; then the knob and the seek; then the flag and Set as Board Frame; and last the camera and footage boards and the larger row.

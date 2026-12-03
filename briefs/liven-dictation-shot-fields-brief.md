<!-- tug-brief: 8023e89c -->
# Dictation, shot fields and a still Script

**Purpose:** Typing a shot's name and note in the Script and the Shots tab is slow and disorienting. Dictation has no key, a click into a field doesn't select what's there, and pressing Return on an edit often scrolls the Script far from where you were working.

---

## Purpose {#purpose}

The user, working in the Script and the Shots tab:

> The editor should support dictation. I should be able to use a keyboard shortcut. Ideally, it would be command D to toggle dictation on and off. And so I should be able to click into the text input areas for shot names and shot descriptions and dictate into those fields. Additionally, when I click into these fields, the entirety of the text should be selected right away so that I can begin typing to type over the content that's already there. Finally, when I edit a shot description or shot name and then hit return, the shot list, and the entire script pane often radically changes its scroll position. It can't do this. When I am done editing any descriptions for a shot in the scripts pane, the scroll position must stay exactly where it was (if at all possible).

There are three problems: no dictation key, a click that doesn't select the field's text, and a scroll jump after Return.

---

## Evidence {#evidence}

**[F01] ⌘D is Duplicate today.** In `Sources/LivenApp/LivenApp.swift`, the Edit menu's `Duplicate` item (`DocumentWindowController.duplicateSelection(_:)`) has the key `d`. No other item in the app uses ⇧⌘D: a search of `Sources/LivenApp`, `Sources/LivenAppCore` and `Sources/Underling` found no other key equivalent on `d` with any modifier. **(verified, read from the code)**

**[F02] The app has no dictation command of its own.** No source file mentions dictation. The Edit menu is titled "Edit", so AppKit may add its own "Start Dictation…" item to it, and that item has no key the user can reach easily. Every place that takes text is an `NSTextView`: the Script's `UnderlingScriptTextView`, the prompt entry, and the shared field editor behind each `NSTextField`. AppKit's `startDictation:` works in all of them. **(code verified; how AppKit decorates the menu here was not checked in the running app)**

**[F03] A click on a head's name or note puts the caret where you clicked.** `ScriptHeadView.edit(_:at:)` (`Sources/LivenApp/ScriptHeadView.swift`) makes the field first responder and sets a zero-length selection at the click's character. The head's `hitTest` sends name and note presses to the head itself so a drag can begin, and `mouseUp` then calls `edit`. The head's length field isn't in that `hitTest` list, so its clicks reach the field directly, which also places a caret. New Shot's naming (`beginNaming`) already selects all of the name. **(verified, read from the code)**

**[F04] The Shots tab's fields also place a caret on a click.** `ShotRowView`'s name, note and length are plain `NSTextField`s made by `ShotRowView.field` in `Sources/LivenApp/ShotsPanel.swift`. Only `beginNaming` selects all of the name. **(verified, read from the code)**

**[F05] Every saved edit scrolls the Script to the playhead's word.** Return ends a head field's edit, which sends one change through `edit(shot:_:)` and `perform(shots:)` in `DocumentWindowController.swift`. The document saves and reloads, and `documentReloaded()` calls `install(frame:playing:)`. That calls `go(to: f)`, and `go(to:)` calls `showScriptPlace(reveal: .nearest)` whenever the caret didn't place the playhead. That call scrolls the Script so the word at the playhead shows (`UnderlingScriptView.reveal`). If you scrolled away from the playhead to edit a head, the Script jumps back to it. This happens even though the reload keeps the playhead on the same frame (`Reload.playhead`). **(read from the code; not yet reproduced in the running app — the first step of the work confirms it)**

**[F06] Rebuilding the heads re-lays out the whole Script.** `install` and `documentReloaded` set `headsStale`. The next `showScriptPlace` then rebuilds the heads, and setting `UnderlingScriptView.bands` calls `relayBands()` (`Sources/Underling/ScriptView.swift`). `relayBands()` invalidates the layout of the whole text and places the bands later, on the main queue. While the layout is invalid, the text view's height can shrink and the clip view can clamp the scroll origin. A note that changes its number of lines changes its band's height too. This is a likely second source of the jump. **(inference from the code; the reproduction will show whether it moves the view once the reveal in [F05] is gone)**

**[F07] The Shots tab reloads its table on a save.** `ShotsPanel.show(rows:scenes:chosen:current:grayed:)` calls `reloadData()` whenever the list's lines change. Otherwise it reloads the changed rows and calls `noteHeightOfRows`, and a note that changes its number of lines changes its row's height. The panel doesn't keep its scroll position across either path. **(read from the code; whether it visibly jumps is to be confirmed in the same reproduction)**

---

## Decisions {#decisions}

**[B01] ⌘D toggles dictation everywhere, and Duplicate moves to ⇧⌘D.** The user chose this over making ⌘D depend on what has the keys: dictation should be "really nice and easy," on one key that always means the same thing. Edit ▸ Start Dictation (⌘D) starts dictation in whatever text has the keys: the Script, a head's or a Shots row's field, the prompt, or any other field. While dictation runs, the same item reads Stop Dictation, and ⌘D stops it. With no text holding the keys, the item is disabled. Duplicate keeps its place in the Edit menu with ⇧⌘D, which nothing else uses ([F01]).

**[B02] The app has one dictation item: its own.** AppKit's automatic "Start Dictation…" item is turned off (the `NSDisabledDictationMenuItem` default, registered at launch), so the Edit menu has a single item with the key on it.

**[B03] Dictation uses macOS's own dictation through `startDictation:`.** It needs no recognizer of Liven's or Underling's, no permission of its own, and no setting. Underling's `Recognizer` is for takes, not for typing.

**[B04] The click that starts an edit selects the field's whole text.** This covers a shot's name, note and length, in the Script's heads and in the Shots tab. Typing or dictating then replaces the text. A later click in a field that's already being edited places the caret as usual, as renaming in the Finder does. A press that becomes a drag still drags the head ([F03]).

**[B05] A reload that leaves the playhead on its frame doesn't scroll the Script.** The reveal in `showScriptPlace` happens only when the playhead or the caret actually moved: a click on the Score, a marker, Play, a chosen shot, Previous/Next Shot. A save of any edit, a reload from disk, and New Shot's own scroll to its head keep the reveal they already have or none ([F05]).

**[B06] The Script keeps its place across a band relayout.** When the bands change, the Script records an anchor: the head whose field had the keys, or failing that the first character showing at the top. It also records the anchor's distance from the top of the visible area. Once the bands are placed, it scrolls so the anchor stands at that distance again ([F06]). This goes into `UnderlingScriptView`, so every band change keeps the place, not only a head's edit.

**[B07] The Shots tab keeps its place across a reload.** It takes the same approach: the row being edited, or the top row showing, keeps its distance from the top across `reloadData` and row height changes ([F07]).

**[B08] The goal is that the view doesn't move at all.** "Exactly where it was" is the bar. A shift of a few points from a note that gained a line above the anchor is acceptable, because the anchor itself doesn't move. A jump to the playhead never is.

---

## Open Questions {#open-questions}

- **How to stop dictation from code.** Possible ways are a second `startDictation:`, ending the field editor's marked-text session, or briefly taking and giving back the keys. The same answer says how the menu item knows to read Stop Dictation. A short check in the running app settles it before the toggle is written. Whichever way works, ⌘D toggles ([B01]).

---

## Non-goals {#non-goals}

- **⌘D that depends on what has the keys.** Considered and rejected by the user in favor of [B01]: one key that sometimes duplicates and sometimes dictates is harder to trust.
- **Liven's own speech recognition for typing.** macOS dictation already does this in every text view ([B03]).
- **Changing how New Shot names its shot.** It already selects the name, and its keys back to the text are settled.
- **Changing when the Script follows playback.** The reveal while playing stays as it is. Only reveals with no movement behind them go.

---

## Exit {#exit}

An arc. The work starts by reproducing the jump in the running app: scroll away from the playhead, edit a head's note, press Return, and confirm [F05] and [F06]. Then the scroll fixes ([B05], [B06], [B07]), then select-all on the click ([B04]), then dictation and the key move ([B01], [B02]), after the check in Open Questions settles how dictation stops.

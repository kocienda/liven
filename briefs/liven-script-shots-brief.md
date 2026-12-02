<!-- tug-brief: 652ba62e -->
# Making and moving shots in the Script

**Purpose:** Making a shot in the Script, naming it and moving it takes too many steps, and most of what the Script can already do is hidden in a menu. This brief settles one New Shot command with a key and a toolbar button, a shot made from a selection, a clearer drag, keys on a shot's head, and shot comments that become shots.

---

## Purpose {#purpose}

The user, looking at a breakdown of seventeen shots in the Script:

> I want to make it easier to add shots, to move shots around by dragging, to make text selections and indicate that a shot goes right there. I want to add a keyboard command and perhaps even a button up in the toolbar to add a shot. […] perhaps even have a little bit of an aid to add comments for shots in the right format. Give me some ideas for really simplifying and streamlining the use of the script and manipulating and editing shots.

Asked whether Liven should read shot comments or leave them as notes, the user chose that Liven reads them, built last, after the rest.

---

## Evidence {#evidence}

**[F01] New Shot Here has no key and no button.** It is an item of the Score menu (`Sources/LivenApp/LivenApp.swift`, `scoreMenu`) and of the Script's context menu, with an empty key equivalent. It is enabled only while the Script shows a breakdown that reads (`DocumentWindowController.validateMenuItem`, `newShotHere`), so a movie with no shots cannot make its first one this way. **(verified)**

**[F02] New Shot Here ignores a selection.** `DocumentWindowController.newShotHere` takes the selection's `location` alone and calls `ScriptHeads.split(atCharacter:)`, which splits the shot holding that word once. **(verified)**

**[F03] A new shot is named by Liven and nothing takes the keys.** `BreakdownEditing.split` names the shot with `freshName(in:)` and gives it the divided shot's kind; `newShotHere` then selects it. No field of the new head becomes first responder, so naming it and writing its note are two more clicks. **(verified)**

**[F04] The head's grip is its number, and the landing place is a 2 px tick.** `ScriptHeadView.resetCursorRects` shows the open hand over the number alone. A press on the head's ground drags too, but the name and note fields cover most of the head and take the press themselves. The ghost is a view two points wide at the character under the pointer (`ScriptPane.drag(to:)`). **(verified)**

**[F05] A head dropped past its neighbor is not handled.** `TimelineShots.cue` writes the dropped word's quote with no check of order, and the engine refuses shots out of order when the movie is read: "the shots run in the order the file writes them" (`Sources/LivenKit/Breakdown.swift`). So today such a drop writes a movie that does not read. I read both sides and did not run it. **(verified by reading)**

**[F06] Moving a shot among the others is not in the Script.** `BreakdownEditing.move` takes a shot past its neighbors with every place keeping its start. It is reached from the Breakdown tab's Move Shot Up and Down and from a board dragged in the Storyboard, never from a head. **(verified)**

**[F07] The first shot does not drag.** `TimelineShots.held` refuses it, since it starts at 0, and the Script passes its name as `held` so its head is not draggable. **(verified)**

**[F08] Removing a shot gives its words to the one before.** `BreakdownEditing.remove` takes out the shot's whole table; a cued shot's words then fall to the shot before it, and a scene that opened on it opens on the next shot that stays. It asks first where the shot holds sprites (`question(removing:)`). **(verified)**

**[F09] A shot comment is read by nothing, by decision.** `briefs/liven-script-view-brief.md` [B16]: "There is no shot note in the script… A comment such as `<!-- shot wallaby: … -->` is an ordinary comment, shown as not spoken, and read by nothing." Its reason, under that brief's rejected alternatives: "it was a way round the script being edited elsewhere." **(verified)**

**[F10] The user writes shot comments anyway, and they repeat the heads.** In the user's `vhome-2.liven`, the script holds `<!-- shot ai-pin: the Ai Pin hero photo, art/humane-ai-pin.jpg -->` and the shot `ai-pin` under it carries the same name and note. The shots came from Make Breakdown for Script…, whose prompt sends the script whole with its comments. Most comments stand before the paragraph their shot covers; one, `tug-lockup`, stands after its words. Read from a screenshot of the window, not from the file. **(observed)**

**[F11] The Script already checks and completes one kind of comment.** `ScriptAnnotating.problems` puts each problem with a `cast:` comment on its line, `ScriptAnnotating.castToken` completes names inside one, and `Narration.comments(script:)` gives every comment with its text and line. `ScriptChange` writes the script and the movie as one undo step. **(verified)**

**[F12] The toolbar keeps its arrangement.** `DocumentToolbar` sets `autosavesConfiguration`, so an item added to the default set does not appear for a user whose arrangement is saved. The Control Panel kept Play's identifier for this reason. **(verified)**

**[F13] ⌘Return is held by no menu item.** No item of `LivenApp.swift` has Return as its key. The Script's text view passes key equivalents it does not know to `super` (`UnderlingScriptTextView.performKeyEquivalent`). Whether `UnderlingLineEditing.command` or AppKit's text view answers ⌘Return was not checked. **(partly verified)**

---

## Decisions {#decisions}

### One command

**[B01] There is one command, New Shot, and it does what fits the editor that is up.** In the Script it makes a shot at the caret, over the selection ([B06]) or from the shot comment the caret is in ([B15]). On the Stage, in the Score and in the Storyboard it does what Split at Playhead does today. New Shot Here is retitled New Shot in the Score menu and the Script's context menu. One name, one key and one button are easier to learn than three commands that differ by where the user stands.

**[B02] Its key is ⌘Return.** It reads as "break here" and no menu holds it ([F13]). If the build finds the text view or the line keys answer it, the menu's command wins while the Script has the keys.

**[B03] It has a toolbar button, New Shot, which a saved toolbar arrangement shows too.** It stands with Insert's items and is enabled wherever the command is. Because of [F12], the build must make it appear for a user who has never customized the toolbar but has a saved arrangement; adding it to the default set alone is not enough.

**[B04] The new shot's name takes the keys.** After New Shot in the Script, the new head is scrolled to, its name is selected for typing, Tab goes to its note, and Return or Escape puts the keys back in the text with the caret where it was. Making a shot is then ⌘Return, a name, Tab, a note, Return, with no click ([F03]).

**[B05] In a movie with no shots, New Shot makes the first.** The first shot is made as Add Shot makes it, running from 0, and where the caret is past the first word a second is cut there and is the one named. The command is no longer disabled for want of a breakdown ([F01]).

### A shot from a selection

**[B06] With words selected, New Shot makes a shot of exactly those words, as one undo step.** A cut is made at the selection's first spoken word and another at the first spoken word after its last. The shot that starts at the selection's start is the new one, and it is the one named ([B04]). Where an end already stands on a cut, only the other cut is made. Cuts inside the selection stay as they are. A selection holding no spoken word is refused in words, as New Shot Here refuses today.

**[B07] The carved shot is `full` where the shot it divides is `camera`, and otherwise takes that shot's kind. The tail always takes the divided shot's kind.** Words carved out of a camera shot are nearly always a cutaway, and the kind is one click to change in the head. A caret with no selection keeps today's rule: the new shot takes the divided shot's kind.

### The drag

**[B08] A head is dragged from anywhere on it.** A press that moves four points before it is released drags the head, over the number, the ground, the name or the note; a click without that movement still edits the field under it. The kind's popup and the fields a kind alone has stay controls. The open hand shows over the whole head ([F04]).

**[B09] The ghost is the head itself, and the words that change hands are tinted.** While a head is dragged, a ghost of the head stands above the line it would land on, and the stretch of words the shot would gain or lose is tinted, so the result is seen before the drop.

**[B10] A drag snaps to word starts, with sentence and paragraph starts pulling harder.** Every word start stays reachable. How far the stronger places pull is a matter of feel, settled in the build.

**[B11] A head dropped on a word starts its shot on that word, wherever the word is.** Between its neighbors this is today's move of a cut. Past a neighbor, the shot's table moves in the file to follow the shot that holds that word, it is cued there, and the words it left join the shot before it, as when a shot is removed ([F08]). It carries its kind, name, note and sprites. It is one undo step. This repairs [F05], and it keeps the drop where the ghost showed it. The first shot still does not drag ([F07]), and no shot is dropped on the first word.

This replaces the first sketch's "the shot changes places with its neighbor". Changing places would land the shot on the neighbor's start, not on the word under the ghost, and one drag would mean two things by where it ended.

### Keys on a head, and a shot's stretch

**[B12] A selected head takes keys.** ⌥← and ⌥→ move its cut one word, and with Shift one sentence. Delete removes the shot as Remove Shot does, asking first where it holds sprites ([F08]). Return opens its name for typing. The first shot's cut does not move.

**[B13] ⌃⌘↑ and ⌃⌘↓ go to the previous and the next head**, from the text or from a head, selecting the shot and scrolling to it. If the build finds either chord taken, another pair is chosen there and listed in the Score menu.

**[B14] The selected shot's stretch is drawn in the gutter.** A bar runs beside the line ruler down every line the selected shot's words stand on, so where a shot ends is seen without reading down to the next head.

### Shot comments

**[B15] Liven reads shot comments as pending shots. This reverses [B16] of `briefs/liven-script-view-brief.md`.** That decision's reason was that a comment was a way round the script being edited elsewhere ([F09]); the script is now edited in Liven, and the user writes these comments while writing ([F10]). A shot still lives only in the movie. The comment is a typed way of asking for one, and it is gone once the shot is made.

**[B16] The form is `<!-- shot name: note -->`, with an optional kind before the name**, as in `<!-- shot split projects-note: the note as written -->`. The name follows the rules a shot's name follows today. With no kind, the shot is `full`.

**[B17] A comment that names a shot the movie already has is an ordinary comment.** It shows no pending head and no problem. The user's present scripts are full of these ([F10]) and must read exactly as before.

**[B18] A pending shot is drawn as a dashed head on its comment's line, with a Make Shot button.** Make Shot, and New Shot with the caret in the comment ([B01]), makes the shot and takes the comment out of the script, as one undo step across the two files ([F11]). Make All Shots from Comments, in the Score menu, does every pending one as one step.

**[B19] A shot made from a comment covers the paragraph after it.** It is cued on the first spoken word after the comment. A second cut is made at the first spoken word of the paragraph after that, unless a cut stands there, and that tail takes the divided shot's kind. This fits where the user puts most comments ([F10]); one that lands wrong is fixed by a drag ([B11]).

**[B20] The Script helps type the form and checks it.** Inside `<!-- ` the completer offers `shot` and `cast:`. Insert Shot Note, in the Script's context menu and the Score menu, types the frame at the caret's line with the caret on the name. A pending comment with a name that cannot be a shot's, or a kind that is no kind, is underlined on its line with why, as a cast annotation's problem is ([F11]).

**[B21] Make Breakdown for Script… keeps pending shots.** Its prompt lists each pending comment's name, kind and note as fixed, as it lists the cast a script's annotations say, so the assistant proposes around them and does not rename or drop them.

### Around all of it

**[B22] `docs/liven.md` "The app", `CLAUDE.md` and the assistant's instructions say the new behavior in the arc that lands each part.** The assistant's words for the Script must not go on saying a shot comment is read by nothing once [B15] lands.

---

## Open Questions {#open-questions}

- **What becomes of a scene that opens on a shot dragged past its neighbors ([B11])?** The scene could go with the shot, or stay at its place in the script and open on the shot that follows, as it does when its first shot is removed ([F08]). Staying is my recommendation, since a scene is a stretch of the script. It needs the user's eye only if the build finds a case where staying leaves a scene with no shots.

---

## Non-goals {#non-goals}

- **Changing places with a neighbor by a drag in the Script.** Replaced by [B11]. Move Shot Up and Down and the Storyboard's drag keep that meaning where the stretches are fixed.
- **A shot comment as a second home for a shot.** A comment is taken out when its shot is made ([B18]); name and note are never kept in two places and reconciled.
- **Reading a shot comment for an existing shot's note.** [B17]: nothing writes a head from a comment that names a shot already made.
- **Typing a kind, name and note in one field.** [B04] uses the head's own fields in order.
- **New commands in the Breakdown tab or the Storyboard.** New Shot there is today's Split at Playhead under the new name, key and button ([B01]); their own gestures stay as they are.

---

## Exit {#exit}

An arc, or a run of arcs, in this order. Each part stands alone and can land before the next is opened.

1. **The command, its key, its button and the name taking the keys** ([B01]–[B05]). The smallest part and the largest daily gain.
2. **A shot from a selection** ([B06], [B07]). One new edit beside `BreakdownEditing.split`, tested with no window.
3. **The drag** ([B08]–[B11]): the head as its own grip, the ghost head and tint, snapping, and a drop past a neighbor. The move across neighbors is logic in `LivenAppCore` with tests; the rest is the Script's views.
4. **Keys on a head, going between heads, and the gutter bar** ([B12]–[B14]).
5. **Shot comments as pending shots** ([B15]–[B21]), last, by the user's word. It needs a reader of the form beside `ScriptAnnotating`, the pending head, Make Shot and Make All, the completer and Insert Shot Note, the problems, and the prompt's list.

[B22] rides with each part.

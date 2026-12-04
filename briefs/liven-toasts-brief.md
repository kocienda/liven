<!-- tug-brief: 39cea677 -->
# Toasts in place of the message bar

**Purpose:** The colored bar across the top of the Stage looks poor, shows one message at a time, mostly cannot be closed, and covers the editor under it. Replace it with toasts: small dismissible cards in a stack, confined to the movie's own window.

---

## Purpose {#purpose}

In the user's words: "the basically crap colored bar here is terrible, and we need to replace it." They want the messages modeled on the web's toasts, with macOS notifications as a reference for the look, but kept inside the app, and more narrowly inside the window of the movie being worked on. The messages "need to be dismissible, they need to be stackable, and they need to look a whole lot better with better color choices."

The screenshot that prompted this shows an amber refusal ("`open` is a camera shot, which Liven draws nothing for…") as a muddy brown strip lying over the first row of the Audition.

---

## Evidence {#evidence}

**[F01] The bar's fill is a blend of the kind's color toward black or white.** `MessageBar.updateLayer` (`Sources/LivenApp/MessageBar.swift`) fills the whole strip with the system color blended 72% toward black in the dark appearance and 84% toward white in the light. In the dark, that blend turns `systemOrange` into the brown in the screenshot. **(verified, read in the code)**

**[F02] Only one message shows at a time.** `BarMessage.showing` (`Sources/LivenAppCore/BarMessage.swift`) picks one by rank: the scene's failure, then the bake's progress, then the window's hint, then the document's notice, then a cast member's missing beats or a scene's missing style note. Everything below the winner is hidden. **(verified)**

**[F03] Only a done can be closed.** `BarMessage.closable` is true for `.done` alone. A refusal's lifetime is `.untilNextPress` on the Stage, so over the Script, the Storyboard or the Audition, where there is no Stage press, it stays indefinitely. **(verified in the code; the screenshot shows the case)**

**[F04] The bar covers the editor.** `DocumentWindowController` pins the bar's top, leading and trailing edges to the canvas's, and it lies over whichever editor is up. **(verified)**

**[F05] Each source holds a single slot.** The window keeps one `hint: BarMessage?` (`DocumentWindowController.swift`, set through `tell(_:)`), and the document keeps one `notice: BarMessage?` (`Document.swift`). A second message from either source overwrites the first. `LibraryPanel.onNotice` routes into `tell`. **(verified)**

**[F06] The six kinds are already separate from their look.** A message's sender names only its kind: failure, progress, note, refusal, guide or done, with a partial done. `BarMessage` turns the kind into the tint, symbol, face, lifetime and close control, and `Tests/LivenAppTests/BarMessageTests.swift` holds that table. **(verified)**

---

## Decisions {#decisions}

**[B01] Each document window owns one stack of toasts.** Nothing goes to Notification Center or the system's notifications, and nothing is shared between windows; a cast member's window has its own stack. The user asked for messages confined to the movie being worked on, and the window is that movie.

**[B02] The stack stands in the top trailing corner of the editor area.** It sits under the Editor Header, inset 12 pt, over whichever editor is up: the Stage, the Script, the Storyboard or the Audition. The user chose it over bottom center. Cards are 360 pt wide, the newest on top, older ones moving down.

**[B03] At most four cards show.** A fifth pushes out the oldest timed card. A card that stands while a condition holds ([B06]) is never pushed out, so a failure cannot be lost to a run of dones.

**[B04] The card is neutral, and the kind's color appears in its icon alone.** In both appearances the card uses the system's popover material, a 10 pt corner radius, a hairline border and a soft shadow. Text is in the label color at the regular weight. The icon is the system color at full strength. There are no filled color bars and no blended tints. This answers [F01] and follows macOS's own notifications.

**[B05] Every card can be closed.** Each card has a close button, shown while the pointer is over the card and labeled for accessibility. Text stays selectable. This answers [F03].

**[B06] A message is an event or a condition, and the two leave differently.**
- An event happened once: a done or a refusal. It is timed: a done goes after 4 s and a refusal after 6 s (the user agreed to 6 s). The clock stops while the pointer is over the card and while the window is not the key window, so a message posted to a background window is still there when the user comes back.
- A condition holds: the scene's failure, the bake's progress, a note (a missing style, missing beats) and a guide (the pen). It stays while the condition holds and goes when it ends. Closed by hand, it stays closed until its text changes.

**[B07] A message may carry a key, and a keyed message replaces its card in place.** The keys are `scene`, `bake`, `guide`, `style`, `beats` and `drag`. The bake's progress updates one card instead of adding more, and a drag's refusal is withdrawn when the drag moves somewhere it may land. A refusal whose text matches one standing restarts that card's clock instead of adding a second card. This replaces the single slots of [F05] without letting a repeated message flood the stack.

**[B08] The six kinds and their icons stay.** Failure, progress (a spinner in place of an icon), note, refusal, guide and done keep their symbols, with a partial done in amber with a warning symbol. A failure keeps its fixed-width face, since it quotes the engine and the file, and wraps whole. Other text wraps to four lines. Senders keep naming a kind, never a color, as [F06] describes.

**[B09] A card slides in from the trailing edge and fades out, 0.2 s each, and the rest move to close the gap.** With Reduce Motion on, a card only fades. Each new card is announced to VoiceOver through an accessibility announcement.

**[B10] The stack's rules live in LivenAppCore, with no window, and are tested there.**
- `Sources/LivenAppCore/Toast.swift` replaces `BarMessage.swift`. It holds `Toast` (kind, text, key, partial) and `ToastStack`, a value type with the whole logic: post, replace by key, close, expire, hold, and the cap of four.
- `BarMessage.showing` and its ranking go, since every message now shows.
- `Tests/LivenAppTests/ToastTests.swift` takes over what `BarMessageTests` holds of the kinds and icons, and adds the stack's rules.

**[B11] The view is AppKit alone.** `Sources/LivenApp/ToastStackView.swift` replaces `MessageBar.swift` and draws the stack and its cards. `DocumentWindowController` posts to the stack wherever it now sets `bar.message`, `hint` or calls `tell(_:)`; `Document.notice` and `LibraryPanel.onNotice` become posts to the same stack. The window's centered message for a movie with no picture is a different surface and stays as it is.

**[B12] The documents follow the code.** `Liven.xcodeproj` gains the two new files and loses the two they replace. `CLAUDE.md` and `docs/liven.md` say "toast" where they now say "bar" for this surface.

---

## Non-goals {#non-goals}

- **macOS notifications.** Rejected: the user wants the messages confined to the app and to the movie's window, and the system's notifications are neither.
- **Bottom center of the editor area.** Considered as the stack's place and passed over for the top trailing corner.
- **A button on a toast** (an action such as "Open the Shots tab"). Not in this work; a later change can add one to the card.
- **A history of past toasts.** A toast that has gone is gone.
- **Changing which messages are sent or what they say.** The senders and their words stay; only how the messages are held and drawn changes.
- **Keeping a ranking among messages.** Every standing message shows, so no message hides another.

---

## Exit {#exit}

An arc. Its natural order:

1. `Toast` and `ToastStack` in LivenAppCore, with `ToastTests` covering every rule in [B03], [B06] and [B07].
2. `ToastStackView` and the card in LivenApp, drawn per [B04], [B05] and [B09].
3. Rewire the senders in `DocumentWindowController`, `Document` and `LibraryPanel`, then remove `MessageBar` and `BarMessage`.
4. Update the Xcode project, `CLAUDE.md` and `docs/liven.md`, and check the cards in the running app in both appearances and over every editor.

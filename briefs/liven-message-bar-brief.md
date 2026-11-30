<!-- tug-brief: fbee9057 -->
# The Stage's message bar says what kind of message it is

**Purpose:** Every message over the Stage is drawn in the same red bar, so "Added `x` to the External Cast." looks like something went wrong. Each message should say what kind it is, and look like it.

---

## Purpose {#purpose}

The user, on the bar shown after Add to External Cast: "This red banner makes it look like something wrong happened. We need to color and modify the look of these banner messages for different reasons and circumstances."

The bar across the top of the Stage carries failures, refusals, instructions, progress, notes and confirmations, and draws nearly all of them as an alarm. Red should mean that something broke, and only that.

---

## Evidence {#evidence}

**[F01] One bar draws every message, and it has two looks.** `ErrorBar` (`Sources/LivenApp/ErrorBar.swift`) is a white monospaced label on a `systemRed` fill at 0.92 alpha, or on `darkGray` when `quiet` is set. It has no icon, no close control and no timer. **(verified)**

**[F02] One function picks the message and whether it is quiet.** `showFailure()` (`Sources/LivenApp/DocumentWindowController.swift:724`) shows the first of `doc.failure`, the bake's progress, `hint`, `doc.notice`, then, for a cast member, its missing beats, or else the style's `missingNote`. It sets `quiet` only for the bake's progress and the missing-style note. Everything set through `hint` or `doc.notice` is red. **(verified)**

**[F03] `hint` is set by `tell(_:)`, and many kinds of message go through it.** `tell` (`DocumentWindowController.swift:1842`) carries engine and `Refusal` messages, guard refusals such as "A shot is named in the Breakdown", the pen's instructions ("Drawing a path: click for a corner…", "Select the points to delete…"), thrown errors as `"\(error)"`, and confirmations such as "Saved the template `y`." from Save As Template. It is cleared on the next press on the Stage (`pressed(at:)`, which sets `hint = nil`). **(verified)**

**[F04] The Cast panel's confirmations arrive as red hints.** `LibraryPanel.copy(named:…)` (`Sources/LivenApp/LibraryPanel.swift:725`) sends "Added `%@` to the External Cast", "Updated `%@` from the External Cast" and "…is already the same" through `onNotice`, which the window wires to `tell`. A partial copy appends ", without: …". **(verified)**

**[F05] `Document.notice` carries saving failures and one guard.** `Document.notice` (`Sources/LivenApp/Document.swift:65`) is set to an edit's error ("`<edit>: <error>`"), a dropped or refused edit's reason, the narration not being set, "The scene the AI left does not read…", "The new names were not saved…", and `formReadOnly`, a refusal to edit a form below the full one. It is cleared when an edit saves. **(verified)**

**[F06] With no picture at all, the window speaks instead of the bar.** `say(_:)` (`DocumentWindowController.swift:911`) writes into a separate `message` label when there is no drawing. It is not the bar. **(verified)**

---

## Decisions {#decisions}

**[B01] A bar message has one of six kinds: failure, progress, note, refusal, guide and done.** A failure means something broke: the scene doesn't read, or an edit wasn't saved. Progress is work under way, like the physics bake. A note is a fact that isn't a fault, like a missing style, missing beats, or "already the same". A refusal means what was asked isn't allowed here. A guide is how to work the mode you are in. Done means an action worked. These six cover every message the bar carries today ([F02]–[F05]).

**[B02] A done that left something behind is a done drawn as partial.** "Copied without: …" and "Saved without: …" mean the action worked but something was left out. It is a done, with an amber fill and a warning icon in place of the green check. It fades and closes the same way as any done.

**[B03] Each kind is drawn on a pale tint of its own color, with dark text and an icon.** The user chose a pale tint over a dark neutral fill, and asked for icons. The fill is close to opaque so the text reads over any scene ground. In the dark appearance the same rule gives a deep tint with light text. Only a failure is red, so red keeps meaning broken.

| Kind | Tint | Icon |
|---|---|---|
| failure | red | `xmark.octagon.fill` |
| progress | gray | a spinner |
| note | gray | `info.circle.fill` |
| refusal | amber | `hand.raised.fill` |
| guide | the accent color | `pencil.tip` |
| done | green (amber when partial) | `checkmark.circle.fill` (`exclamationmark.triangle.fill` when partial) |

**[B04] Only a failure is set monospaced.** A failure quotes the engine and lines of the scene file, where a fixed-width face helps. Every other kind is set in the system font, as ordinary interface text.

**[B05] Each kind has its own lifetime.** A failure stays until the file reads again. Progress stays until its work finishes. A note stays while its condition holds. A refusal goes at the next press on the Stage, as a hint does today. A guide stays while its mode is on. A done fades after 4 seconds, goes at the next press, and has an `x` at its right end to close it sooner. Only a done has the `x`, which is what the user asked for.

**[B06] A message names its kind where it is sent, and the bar decides how it looks.** `tell(_:)`, `Document.notice` and `LibraryPanel.onNotice` carry a kind with their text. The bar turns the kind into its tint, icon, face, lifetime and close control. No caller picks a color.

**[B07] The bar's value type and the rule for which message wins move to `LivenAppCore`.** A `BarMessage { kind, text }` (with a partial mark for [B02]) and a pure function holding [F02]'s order (failure, progress, hint, notice, then the cast member's missing beats or the style note) live in `LivenAppCore`, so `Tests/LivenAppTests/` can test them without a window. The view becomes `MessageBar`, with a `kind` in place of `quiet`.

---

## Non-goals {#non-goals}

- **The window's own message when there is no picture ([F06]).** It is a different surface, and keeps its look.
- **A dark neutral fill with colored icons.** This was proposed and the user chose the pale tint instead ([B03]).
- **A close control on kinds other than done.** The user asked for it on done. The others already clear on their own conditions ([B05]).
- **Alerts.** Panels shown through `NSAlert` (`LibraryActions.say`, `Asking`, a failed copy's `NSAlert(error:)`) are not the bar and are untouched.
- **Rewording messages.** This brief changes how messages look, not what they say.

---

## Exit {#exit}

An arc. A likely order:

1. Add `BarMessage`, its kinds and the rule for which message wins to `LivenAppCore`, with tests.
2. Replace `ErrorBar` with `MessageBar`: tint, icon, face, the done's 4-second fade and its `x`.
3. Give `tell`, `Document.notice` and `LibraryPanel.onNotice` a kind at every place they're called.
4. Check each kind in the running app, in both the light and the dark appearance.

The new view file has to be added to `Liven.xcodeproj` as well as the package.

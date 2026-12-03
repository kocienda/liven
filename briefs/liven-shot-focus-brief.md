<!-- tug-brief: 00ed43c4 -->
# One focus model for a shot's head

**Purpose:** Editing a shot's name and note in the Script flickers between several highlight looks. The system focus ring is thick, sits right against the text and has poor contrast in dark mode. The user wants a simple, stable way to focus and edit a shot.

---

## Purpose {#purpose}

The user, editing shot names and descriptions in the Script and the Shots tab:

> These focus rings. They seem far too thick. They are far too close to the actual text. In other words, there's not enough padding in the text entry field. And, at least in dark mode, the color contrast is terrible. And so, actually, in each shot, in the script, there's, like, three levels of focus that can be had, on the shot itself, and then on the description, and on the shot name. And as I've clicked around, I see these different focus levels flashing with one to the other. Look, this needs to be sorted out. This cannot be complicated. We need a nice, stable, usable interaction model for focusing and editing elements in the script.

The user's screenshot shows a note field being typed in. The system's blue ring sits tight against the placeholder text, inside a head whose section is tinted as selected.

---

## Evidence {#evidence}

**[F01] A head can show four looks, each driven by its own state.** In `ScriptHeadView.blockStyle` (`Sources/LivenApp/ScriptHeadView.swift`):
- `selected` tints the whole section and the bar in the accent (0.10 and 0.24).
- `current` gives the bar a lighter accent tint (0.16).
- `hasKeys` (the head itself is first responder) adds a 2-point accent outline round the bar (`edge`, `edgeWidth: 2`, drawn by `UnderlingScriptTextView` in `Sources/Underling/ScriptView.swift`).
- A field being typed in shows AppKit's focus ring.

**(verified, read from the code)**

**[F02] The focus ring hugs the text.** The head's name and note fields, and the Shots tab's, are built by `field(_:)` as `SelectingField`s with `isBordered = false` and `drawsBackground = false`. Their focus ring is left at the default, so AppKit draws it on the field's own frame, which is the text's frame with no padding. **(verified, read from the code; the look is the user's screenshot)**

**[F03] Focus moves in steps, and each step is drawn.**
- A click on a head's name or note runs `mouseUp`, then `edit(_:)`, which gives the keys to the field. The outline goes and the ring appears. A click on a field doesn't select its shot, so a shot can be typed in while it isn't the selected one.
- Return or Escape runs `typingEnded()`, which gives the keys back to the head. The ring goes and the outline comes back.
- A click on another head selects it through `onSelect`, which leads to `select(shots:)`, then `showShots` and the playhead move. It also gives that head the keys, so the outline moves first and the tint follows on a later redraw.
- `restyled()` runs once per change, through `becomeFirstResponder` and `resignFirstResponder` and each `didSet`, and some of those calls are sent asynchronously.

That is the flashing the user sees. **(read from the code; the flash itself is the user's report)**

---

## Decisions {#decisions}

**[B01] A shot has two main looks, selected and a field being typed in, plus a quiet mark for keys.** Selected tints the section as today. Typing in a field shows that field's own box ([B03]). The 2-point accent outline for "the head has the keys" is replaced by a quieter mark ([B02]). The `current` tint stays: it shows where the playhead is, not focus.

**[B02] A head that has the keys shows a quiet mark, kept on the user's word to try it.** The 2-point outline becomes a 1-point outline in the accent color at about 40% opacity, inset in the bar. It shows only while the head itself holds the keys, never while one of its fields does, so it never appears next to a field's box. The user chose to keep a mark for now rather than drop it, and will judge it in use. If it still reads as a third focus level, the next step is to drop it and let the selection tint say which shot has the keys.

**[B03] A field being typed in draws its own text box, not the system focus ring.**
- The ring is turned off (`focusRingType = .none`).
- While its text is being edited, the field draws a rounded box with a solid text-background fill and a 1-point accent border. It has about 6 points of padding left and right and 3 above and below.
- The colors are chosen to read clearly in both dark and light mode.
- The padding is always part of the field's layout, so the text doesn't move when typing starts or ends. The head's fitting (`ScriptHeadFit`) and the Shots tab row's (`ShotRowFit`) take the padding into account.

**[B04] Hovering over an editable field shows a faint version of that box**, so you can see what can be typed in before you click.

**[B05] A click on a field selects its shot first, in the same step.** It selects the shot just as a click on the head does, playhead included, and then gives the field the keys with its text selected whole (the select-all behavior already in place). The tint and the field's box appear together. Return or Escape ends the typing and leaves the shot selected with the head holding the keys. The field's box goes and the quiet mark ([B02]) comes back.

**[B06] A change of focus is drawn once, after it settles.** Focus and selection changes from one gesture lead to a single restyle, after first responder and selection have both reached their final state. No in-between look is ever drawn.

**[B07] The Shots tab uses the same field box.** That covers a row's name, note and length, and the kind's number fields (`ShotKindFields`: inset, scrim). A row's table selection highlight stays as it is. The box is one shared component built on `SelectingField`, so the head and the row can't drift apart.

---

## Non-goals {#non-goals}

- **Dropping the keys mark now.** Considered and recommended. The user wants to try the quiet mark first ([B02]).
- **Changing the selection tint or the playhead tint.** They aren't the problem the user reported.
- **Changing the Storyboard's in-place note editing.** The report is about the Script and the Shots tab.

---

## Exit {#exit}

An arc, in this order:
1. The shared field box and hover ([B03], [B04]), first in the head and then in the Shots tab ([B07]).
2. The quiet mark ([B02]).
3. Selecting the shot on a click into a field, and one restyle per gesture ([B05], [B06]).

Check by eye in the running app, in dark and light mode, clicking between heads, fields and the text.

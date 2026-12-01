<!-- tug-brief: 85aaeab4 -->
# The Property Inspector as one accordion, with States in it

**Purpose:** The Property Inspector is tabs stacked on tabs, so what a sprite is, how it moves and what the scene is can never be seen together. It becomes one accordion of sections that open, close and reorder, built on a new accordion component in Underling, and States move into it as a section.

---

## Purpose {#purpose}

The user, looking at the inspector with Format | Acts | Document at its head and Document | Style under that:

> The inspector sidebar should be reworked into a single accordion of sections, rather than stacked tabs. I need to be able to reorder the sections and open/close them at will. The State controls and feature can move here, into an accordion section.

Earlier in the same conversation, about States: "We keep States as a feature. They're super useful. But we need a different way to view them, create them, and edit them."

And on how the accordion is made, after it was established that AppKit has none:

> Yep, make it in Underling. Make it *nice*. Total AppKit API style and conventions. […] Give Underling a great component.

---

## Evidence {#evidence}

**[F01] The inspector is two levels of tabs.** `Sources/LivenApp/InspectorView.swift` holds a segmented control `head` of `InspectorSegment.allCases` (Format, Acts, Document), and under Document a second `Segments(["Document", "Style"])` built in `build(_:)`. Its `Showing` enum has one case per tab's content (`document`, `style`, `params`, `things`, `acts`), so exactly one of them is built at a time. **(verified)**

**[F02] Which tab shows is a tested rule that moves with the selection.** `Sources/LivenAppCore/InspectorSegments.swift`: nothing selected shows Document and offers only Document; selecting something shows Format, or Acts if Acts was last chosen while something was selected. Document and Style are unreachable in one click while a sprite is selected only in the sense that the tab must be changed; Format and Acts are not offered at all with nothing selected. **(verified)**

**[F03] The sections already exist as titled panes.** A section is a `PaneStack(title, rows)` (`Sources/LivenApp/PaneViews.swift`): a bold title, then rows, at the fixed width `Pane.content`. The titles built today are Acts, Cells, Clock, Data, Document, Font, In Each Frame, Note, Params, Position, References, Rotate, Size, Stills, Style and View, plus each shape kind's own fields under `ShapePane.title`, and the Style tab's five `StyleSection`s (ground, palette, shadow, motion, type) in `StylePane.swift`. All are arranged subviews of one `NSStackView` (`panes`) in a scroll view. **(verified)**

**[F04] The selection's head and two notes sit above the panes.** `selectionHead()` gives what is selected and its address. A locked thing gets "Locked: unlock it with its lock in the Score to change it." and every pane dimmed; a thing in a chosen state gets `StateFields.note`, and each pane is passed through `context.held(_, StateFields.allows(.section))`, which disables what a state cannot change. **(verified)**

**[F05] The State control is a pop-up and a pull-down in the Editor Header.** `Sources/LivenApp/EditorHeader.swift` holds Stage | Script at its left and, at its right, the label, a pop-up of Rest and the scene's states (`StateChoice.items`) and a pull-down of `Command` (New State…, Rename State…, Delete State…, Add Go to This State). While a state is shown the header draws the go tint and a band of text (`StateChoice.band`). `StateChoice.offered` says whether a window has states at all (not a cast member, a pile or a `.json` scene) and `StateChoice.live` whether the control takes a choice (a scene drawn, the Stage up). The commands themselves are `StateCommands`, each one undo step. **(verified)**

**[F06] AppKit has no accordion control.** `NSStackView` closes up around a hidden arranged view and can animate it, and the disclosure button style exists (used in `ActsPane.swift`), but nothing gives sections with headers, persistence or reordering as one control. `NSOutlineView` has disclosure and drag reordering but would need whole panes of controls as self-sizing rows. Established from knowledge of the frameworks, not from a fresh search.

**[F07] No open-source package was found worth adopting.** The known ones (JUInspectorView, SFBInspectors) are old Objective-C, and none is believed to offer drag reordering. This is from memory, not verified. `CLAUDE.md` rules "Nothing fetched to build", so a package would have to be vendored in any case.

**[F08] Underling is where reusable components live.** `Sources/Underling/` is "a foundational framework for making apps, on Apple's frameworks alone"; it knows nothing of Liven, names its public views `Underling…View` (`UnderlingScriptView`, `UnderlingAskView`), keeps type and color in `Tokens`, and tests its window-free logic in `Tests/UnderlingTests/`. **(verified)**

**[F09] One caller points at a tab by name.** `InspectorView.showAct(_:)` finds the `ActsList` in the built panes, which today requires the Acts tab to be the one showing; `InspectorView.choose(_:)` and `onSegment` let the window move and read the tab. **(verified)**

---

## Decisions {#decisions}

### The inspector

**[B01] The inspector is one accordion with no tabs.** The Format | Acts | Document selector and the Document | Style selector both go, and `InspectorSegments` with them. One scrolling list holds every section that applies. This is the user's request; it also ends the tab jumping when the selection changes.

**[B02] A section is each titled pane of today; fields are not regrouped.** Of the selection: the kind's own fields (titled by the kind: Text, Rect, Path), Font, Position, Size, Rotate, Clock, In Each Frame, Params, Acts, Note. Of the scene: States, Document, Stills, Data, References, Cells, Style. A cast member's window has its own, Params and View. Keeping today's panes makes this a change of container, not of every field's home, so each pane's contents and state-gating ([F04]) carry over unchanged.

**[B03] Style is one section.** Its inner heads (Ground, Palette, Shadow, Motion, Type) stay inside it as they are. Five more top-level sections would crowd the list for something reached less often than a sprite's fields.

**[B04] A section shows only when it applies, and keeps its place when it does not.** With nothing selected the list is the scene's sections. Selecting a sprite adds its sections at their places in the one order; nothing is replaced, so Document, Style and States stay reachable while a sprite is selected. A section that is absent is hidden, not removed from the order.

**[B05] The selection's head and the locked and state notes stand above the list and are not sections.** They say what the sections below are about, so they cannot be closed or dragged away.

**[B06] Order and open or closed are the app's, not a scene's.** The same arrangement in every window, as the sidebar's width is, kept in the user defaults through the accordion's `autosaveName` ([B12]) and written into no scene file. View ▸ Reset Inspector Sections puts the default back.

**[B07] The default order is the selection's sections, then the scene's.** The kind's fields, Font, Position, Size, Rotate, Clock, In Each Frame, Params, Acts, Note; then States, Document, Stills, Data, References, Cells, Style. Closed by default: Clock, In Each Frame, Data, References, Cells. Everything else opens. This puts what was the Format tab first when something is selected, which is what the tabs did.

**[B08] What pointed at a tab points at a section.** `showAct` ([F09]) opens the Acts section and scrolls it into view. The toolbar and the window no longer choose or read a segment.

### States

**[B09] States are a list in a section, not a pop-up.** Rest, then each state in the file's order, one row each. The selected row is the state the Stage shows; clicking a row chooses it. Double-clicking a name renames it. A foot of **+** (New State…), **−** (Delete State…) and **Add Go to This State**. Each is the `StateCommands` edit it is now, one undo step. This is the "different way to view them, create them, and edit them": the states are all visible at once and the commands sit beside them.

**[B10] The Editor Header keeps Stage | Script and loses the State control, but keeps the tint and the band.** While a state is shown the header still wears the go tint and says "Changes are kept in …", at the right where the control was, and a click on the band opens the States section. Choosing a state changes what every edit writes ([F04]), so that must be visible when the States section is closed or scrolled away.

**[B11] State stays the Stage's.** The States section is absent where `StateChoice.offered` is false and dimmed where `StateChoice.live` is false, the rules the header's control follows now ([F05]).

### The component

**[B12] The accordion is a component of Underling, in AppKit's own API style.** It should read as if it shipped beside `NSSplitView` and `NSTabView`, and knows nothing of Liven. The user's instruction; [F06], [F07] and [F08] are why it is built and where.

- `UnderlingAccordionView: NSView` holds `UnderlingAccordionItem`s, as a split view holds `NSSplitViewItem`s: `items`, `addItem(_:)`, `insertItem(_:at:)`, `removeItem(_:)`, `moveItem(at:to:)`, `item(withIdentifier:)`.
- `UnderlingAccordionItem`: `identifier` (`NSUserInterfaceItemIdentifier`), `title`, `view` (any view, sized by Auto Layout), `isCollapsed`, `isHidden` (absent but keeping its place), `detail` (a word at the header's trailing edge), `accessoryView` (a control there instead), `canCollapse`, `toolTip`.
- `setCollapsed(_:for:animated:)`; `expandAll(_:)` and `collapseAll(_:)` as actions a menu item can target, validated through `validateUserInterfaceItem`; `scrollItemToVisible(_:)`.
- `UnderlingAccordionViewDelegate` in should / will / did form (`accordionView(_:shouldCollapse:)`, `shouldExpand`, `shouldMoveItem:toIndex:`, and did-collapse, did-expand, did-move), with matching notifications.
- `autosaveName`, as `NSSplitView` and `NSTableView` have: the order and what is collapsed are kept in the user defaults under it and restored as items are added. An item the saved order has never seen takes the place it was added at; a saved identifier with no item is kept for when it returns.
- `allowsReordering`, `floatsHeaders` and `animates` as properties.

**[B13] How the component behaves is part of the decision, not polish to trim.** "Make it nice" is the requirement.

- **Header:** the whole width is the target: a triangle that turns, the title, the trailing detail or accessory, with hover and pressed states. A click toggles. Option-click sets every section to what the clicked one becomes.
- **Open and close are animated,** the body revealed under a clip while what is below slides, in one animation group. Reduce Motion makes it a cut. Many changes at once (Option-click, a restore) are one layout pass.
- **Scrolling stays put.** The header clicked does not move under the pointer. Opening a section scrolls only as far as needed to show its body, or its top where the body is taller than the view. Closing a section above the view does not move what is being read.
- **Headers float:** while a long section scrolls, its header stays pinned at the top until the next header pushes it off, as a table's group rows do.
- **Reordering:** a drag past a few points lifts the section, drawn as its header alone, the others parting to show the gap it will fall into; the view autoscrolls at its edges; Escape puts it back; the drop settles with an animation. A press that does not move is still a click.
- **Keyboard:** a header takes focus under full keyboard access. Space or Return toggles, Left closes and Right opens as in an outline, Up and Down move between headers, ⌥⌘↑ and ⌥⌘↓ move the section.
- **Accessibility:** a header is a disclosure triangle with its title and expanded state, its section a group named by it, and Move Up and Move Down are custom actions, so reordering needs no drag.
- **A collapsed body is out of the view hierarchy,** so it costs no layout, and is put back when opened.
- **Looks:** type and color from `Tokens`; a hairline between sections; right-to-left, dark and light, and Increase Contrast honored.
- **A header's menu:** Collapse All and Expand All, and whatever the host adds.

**[B14] The component's state is a window-free model, tested in `Tests/UnderlingTests/`.** The order, the collapsed set, hidden items, a move, and what autosave writes and restores (including an unseen item and a saved identifier with no item) are logic with no view, as Underling's other components are split ([F08]).

**[B15] Liven's part of the logic is `InspectorSections` in LivenAppCore.** An `InspectorSection` id per section; which sections apply to a selection and a window (a scene, a cast member, a pile, a `.json` scene; the selection's kinds; the state rules of [B11]); and the default order and open set of [B07]. Tested with no window. It replaces `InspectorSegments`, whose tests go with the rule they held: the tab rule is reversed by [B01], not carried, and the commit says so.

**[B16] `InspectorView` holds one `UnderlingAccordionView`, an item a section.** Each item's body is the section's `PaneStack`, whose bold title the item's header replaces. A closed section's header may say one thing in its `detail`: States the state shown, Style the style's name.

**[B17] The work is done on an arc, not on `main`.** It touches every pane, adds a component to Underling and removes a tested rule; the header change before it was small enough for `main`, and this is not.

**[B18] `docs/liven.md` "The app" and `CLAUDE.md` are brought up to date in the same work:** the inspector as an accordion, the States section, the Editor Header without its State control, and the accordion among Underling's components.

---

## Open Questions {#open-questions}

- **Whether a closed section's body is built at all.** [B13] takes a collapsed body out of the view hierarchy; whether Liven also skips building its controls until it opens (a cost saved on every selection change, against a refresh path that must cope with a body made late) is best settled by measuring a selection change with every section present.

---

## Non-goals {#non-goals}

- **A table of what a state holds.** The States section is view, create, rename, delete, choose and Add Go. A state's values are still changed by choosing it and editing on the Stage and in the sections. Editing a state's overrides as a list is later work.
- **Regrouping fields.** Merging Position, Size and Rotate, or splitting Style into five sections ([B03]), is not part of this. Sections are today's panes ([B02]).
- **Sections torn off into palettes of their own.**
- **A third-party accordion.** Considered and rejected: nothing known offers reordering, the candidates are old Objective-C, and the repo fetches nothing to build ([F07]).
- **`NSOutlineView` as the base.** Considered and rejected: it brings disclosure and drag reordering, but whole panes of controls as self-sizing rows fight the table on focus, sizing and scrolling ([F06]).
- **Per-scene or per-window arrangements.** The order and what is open are the app's ([B06]).
- **Changing what a state may change.** `StateFields` and `StateEditing` are untouched.

---

## Exit {#exit}

**An arc.** Its work falls in an order:

1. The accordion in Underling: the model and its tests ([B14]), then the view, item and delegate ([B12]) with the behavior of [B13]. It can be built and exercised with placeholder bodies before Liven uses it.
2. `InspectorSections` in LivenAppCore with its tests ([B15]), and `InspectorSegments` removed.
3. `InspectorView` rebuilt on the accordion ([B16]): the tabs gone, every pane an item, the head and notes above ([B05]), autosave and View ▸ Reset Inspector Sections ([B06], [B07]), `showAct` re-pointed ([B08]).
4. The States section ([B09], [B11]), and the Editor Header reduced to Stage | Script with its band ([B10]).
5. `docs/liven.md` and `CLAUDE.md` ([B18]), then `just test-underling`, `just test-app` and a look at the built app: nothing selected, a shape, a group, a cast member's use, a cast member's window, a state chosen, a locked sprite, the Script up.

The engine is not touched, so the frame gate has nothing to move.

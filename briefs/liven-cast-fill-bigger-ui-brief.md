<!-- brief-skeleton v1 -->

# A Cast that fills its panel, with a thumbnail size control, and a bigger UI on Keynote's scale

**Purpose:** The Cast panel leaves nearly half its width empty and has no way to change the size of its pictures, and the app's controls and type are small throughout. The user wants the Cast to use the space to its right, a thumbnail size control, and a generally bigger UI, with Keynote's inspector as the exemplar.

---

## Purpose {#purpose}

The user's words: "cast view must use more of the available space to the right, and should also include a thumbnail size control. Make the UI generally bigger throughout the app. LOOK AT KEYNOTE as an exemplar of excellent inspector design."

Three things are asked for:

- the Cast's grid fills the panel's width;
- the Cast gains a control for the size of its thumbnails;
- the app's UI is bigger throughout, on the scale Keynote's inspector uses.

---

## Evidence {#evidence}

Keynote's window and Liven's were captured side by side with `screencapture` on 2026-11-26 and measured from the 2x pixels. Keynote is Keynote Creator Studio on macOS 27.

**[F01] The Cast's grid is two columns, whatever the panel's width.** `grid(_:)` in `Sources/LivenApp/LibraryPanel.swift` strides the items by 2, and each `LibraryItemView` is pinned to `LibraryPanel.picture.width`, 96 pt. In the 400 pt sidebar captured, the grid ends at about 210 pt and about 180 pt to its right is empty. The sidebar's width is dragged between 260 and 640 pt (`SidebarWidth` in `Sources/LivenAppCore/Sidebar.swift`), and a wider sidebar only widens the gap. **(verified)**

**[F02] The Cast's type and controls are the smallest in the app.** A member's name and note are set in the mini system size (9 pt), a part's head in the small size (11 pt) and a category's head in mini; the search box and the arrangement control are `.small`. **(verified, read from `LibraryPanel.swift`)**

**[F03] A Cast picture is drawn at one fixed size.** `LibraryPictures.width` and `height` are 192 and 120 px (`Sources/LivenAppCore/LibraryPictures.swift`), which the panel shows at half, 96 by 60 pt, on a 2x screen. A cell wider than 96 pt would show a scaled-up bitmap. **(verified)**

**[F04] The grid is rebuilt whole on every search keystroke.** `layOut()` removes every arranged subview and builds new stack views and a new `LibraryItemView` per member each time `searched(_:)` or `arranged(_:)` runs. **(verified, read from the code; its cost was not measured)**

**[F05] Keynote's inspector is no wider than Liven's.** Keynote's is about 260 pt wide with about 238 pt of content. `Pane` in `Sources/LivenApp/PaneViews.swift` already encodes that: `width` 270, `margin` 16, `content` 238, `control` 24, `rowGap` 9. The earlier inspector brief (`briefs/liven-inspector-brief.md`) set the pane at 270 pt on Keynote's measurements. **(verified)**

**[F06] What Keynote puts in that width is regular-size controls.** Its segmented control and its pop-up are 24 pt tall with 13 pt text; its checkbox rows sit on a 26 pt pitch; a section's title is 13 pt semibold; a hairline the full width of the content separates sections; a pop-up takes the whole content width on a row of its own ("Color Fill") instead of sitting beside a label. Its color swatch is about 64 by 20 pt. **(verified, measured from the capture)**

**[F07] Liven has Keynote's grid and smaller controls on it.** Across `Sources/LivenApp` there are 34 sites that set `controlSize` to `.small` or `.mini` and 35 that set a font under 13 pt (the small or mini system size, or a literal 9 to 12). By file, the control sites: `ShapePane` 6, `TimelineView` 4, `StylePane` 3, `PropPanes` 3, and two each in `StateBar`, `SettingsWindow`, `SettingsAIPane`, `PaneViews`, `LibraryPanel` and `DocumentPane`, and one each in `SidebarView`, `InspectorView`, `BehaviorRows`, `ArrangePane`, `AIConfigPanel` and `ActsPane`. The inspector's tabs, its inner segments and its pop-ups all drew at the small size in the capture. **(verified by `grep`)**

**[F08] The Score's rows are 22 pt.** `TimelineScale.row` is 22, the ruler's time band 24 and the transport 40 (`Sources/LivenAppCore/TimelineScale.swift`). **(verified)**

**[F09] The assistant's text is 12 pt by default.** `standardTranscript` and `standardPrompt` are both 12 in `Sources/LivenAppCore/Sidebar.swift`, each a setting from 10 to 20. **(verified)**

---

## Decisions {#decisions}

**[B01] The Cast's grid fills the panel's width.** The number of columns is as many cells as fit at the chosen thumbnail size, and the cells then stretch so a row ends flush at the right margin. The grid lays out again as the sidebar is dragged. This is the user's first ask, and [F01] is what it answers.

**[B02] The grid is an `NSCollectionView` with a flow layout.** The parts, and the categories within a part, are its sections with headers. It replaces the nested stack views of [F04], so a search keystroke filters items without rebuilding every view, which matters as the cast grows toward a hundred members (`briefs/liven-cast-brief.md`). The user chose this over the lighter alternative of keeping the stack views and computing a column count. What a member does today carries over unchanged: its drag out as a file, its menu, a double-click, a drop on a part joining that part, the New Cast Member… and Make Cast for Script… buttons at a part's head, and the search's "no member matches" line.

**[B03] The thumbnail size control is a slider in a footer at the Cast panel's bottom.** A thin bar under the scrolling grid holds the slider with a small and a large picture glyph at its ends, as Finder's icon view does. The user chose the footer over a third control in the head row, which would crowd the search box at the sidebar's narrowest (260 pt).

**[B04] The thumbnail's range is 64 to 192 pt of cell width, 112 pt by default, kept app-wide.** The value is kept in the defaults beside `CastListing.arrangement`, one value for every window. The picture keeps its 8:5 shape at every size.

**[B05] A picture is drawn at the size it is shown.** `LibraryPictures` takes the size asked, in pixels of the screen's scale, instead of the fixed 192 by 120 of [F03], and the panel's cache of pictures is kept by size. While the slider is dragged the picture already drawn is scaled; the pictures are drawn again once when the drag ends.

**[B06] Below about 88 pt a cell shows its name alone.** The note line is left out at the small sizes, where it would truncate to a few letters; the tooltip still carries it.

**[B07] One scale for the whole app: no small or mini control, no type under 11 pt, and 13 pt for body and control text.** This is what "bigger" means here, taken from [F06]: Keynote's inspector reads as generous because every control is regular size, not because the pane is wide. Captions stay 11 pt, the one size under 13 that Keynote itself uses for a secondary line. Every site of [F07] moves to it.

**[B08] The inspector stays 270 pt wide.** [F05] and [F06] show regular controls fit in 238 pt of content. If a pane reads tight once its controls grow (the Shape pane's paint rows are the likeliest), 290 pt is the fallback, taken for the whole inspector and not for one pane. The user accepted this.

**[B09] The inspector is laid out as Keynote's is.** Every control is regular size on the existing 24 pt row; the Format, Acts and Document tabs and a pane's inner segments are regular; a hairline the width of the content separates sections; a long pop-up (Stage, Style) takes the full content width on a row under its label, as Keynote's "Color Fill" does.

**[B10] The Cast's type moves to the scale.** A member's name is 11 pt, its note 11 pt in the secondary color, a part's head 13 pt semibold, a category's head 11 pt medium, and the search box and the arrangement control are regular.

**[B11] The Score's rows are 26 pt.** `TimelineScale.row` goes from 22 to 26, a row's name is 12 pt, and the transport's and the ruler's controls are regular. The tests that hold the Score's heights move with the number, which is the decision's own change and no reversal of another.

**[B12] The rest of the chrome goes regular.** The sidebar's Assistant and Cast tabs, the State bar, the Settings panes and the AI panel lose their small controls. The assistant's default transcript and prompt sizes go from 12 to 13 and remain settings; a size the user has already chosen is kept.

**[B13] The sizes live in one place.** `Pane`, extended, holds the type sizes and control heights, and the Cast, the Score and the State bar read them as the inspector does, so the scale is changed once the next time it moves.

---

## Non-goals {#non-goals}

- **A wider inspector.** Rejected for now by [B08]: Keynote's is no wider, and the width is spent on the stage.
- **The slider in the Cast's head row.** Rejected by [B03].
- **Keeping the stack views and computing a column count.** Rejected by [B02].
- **A change to what the Cast lists or does.** Its parts, its members, its menus, its drops and its search are as they are; only how they are laid out and how big they are drawn changes.
- **A change to the engine.** `LibraryPictures` is in LivenAppCore; nothing in LivenKit moves, and no frame of a posted Short does.
- **Underling's own type.** The transcript's and the prompt's sizes are already settings; only their defaults move ([B12]).
- **The toolbar.** Its items are the system's standard size already.
- **SwiftUI.** AppKit only, as the project's rule says; `NSCollectionView` is AppKit.

---

## Exit {#exit}

**An arc.** Its work falls in three parts, which may land in this order:

1. The scale: `Pane` extended with the type sizes and control heights ([B13]), then the inspector's panes moved to regular controls, hairlines and full-width pop-ups ([B07], [B09]), checked by eye at 270 pt against the Keynote capture, with the 290 pt fallback taken only if a pane reads tight ([B08]).
2. The Cast: the collection view and its sections ([B01], [B02]), the footer slider and its kept value ([B03], [B04]), pictures drawn at the size shown ([B05]), the name-alone cell ([B06]) and the Cast's type ([B10]).
3. The rest: the Score's row height and controls ([B11]), and the sidebar's tabs, the State bar, the Settings panes, the AI panel and the assistant's defaults ([B12]).

The logic that needs no window (the column count and cell width for a panel width and a thumbnail size, the kept thumbnail size, the size a picture is drawn at) belongs in LivenAppCore under test; the app is looked at running once at the end, in a light and a dark appearance, at the sidebar's narrowest and widest.

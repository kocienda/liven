<!-- brief-skeleton v1 -->

# The inspector: a 270 pt pane that shows and changes what is selected, and adds a shape

**Purpose:** Liven.app moves, sizes and tilts what is on its canvas, and nothing else about a shape can be changed there: its colour, its word, its acts and its note are still typed in a text file, and a shape cannot be added at all. The user wants a Keynote-style inspector, as Phraso has, where the selection's fields are changed and a new shape is inserted.

---

## Purpose {#purpose}

This is the second of stage 5's three arcs (`briefs/liven-editing-brief.md`, [B01]: the canvas, the inspector, the timeline). The canvas landed as `d7f331b` and the prompt after it as `326ad6a`. That brief's [B11] says what the inspector is, and its Exit says it is opened "on a short brief of its own that cites this one, written when the arc before it has landed and its code can be read". This is that brief.

The user, 2026-11-20 (`briefs/liven-brief.md`, [B14]):

> I want an app that includes a Keynote-style inspector, again, just like Phraso.

And for this brief, what it is to cover: "the 270 pt pane, the selection's fields per shape kind, the document pane with the canvas sizes, a shape's note, its acts as rows, and Insert for adding a shape with starting keys for every kind in ShapeKinds.all. AppKit only, no SwiftUI, no sound." They also asked that nothing be put to them as a question: where a point was undecided, the option I would recommend is written below as a decision marked **my call**, and those are listed again under Open Questions for the user to overrule.

`briefs/liven-editing-brief.md` governs wherever this brief is silent: selection [B05], what a gesture writes [B07], one edit and one save [B08], a file changed underneath [B09], undo [B10].

---

## Evidence {#evidence}

**[F01] The window is one column with no place for a pane.** `Sources/LivenApp/DocumentWindowController.swift` pins `canvas`, `transport` and `prompt` to the content view's leading and trailing edges, top to bottom, with the error bar and the message over the canvas. A new window's content is the scene's aspect fitted inside 1100 × 760 plus `TransportView.height` (40) and `PromptView.restingHeight`; `contentMinSize` is 480 × 240. **(verified)**

**[F02] The controller owns everything the inspector needs to know, privately.** `selection` (a `Selection`: addresses and a scope), `playhead`, `timeline` and `layout` (the `SceneLayout` at the playhead) are private to the controller. The document tells it of a new drawing through `documentReloaded()`; nothing announces a change of selection or playhead to anyone else. The app uses closures and delegates throughout and imports Combine nowhere. **(verified; `grep "import Combine" Sources` finds nothing)**

**[F03] One edit path exists and a field can use it as it stands.** `Document.perform(_:)` takes an `Edit` (a name for Undo, the addresses it `needs`, and a closure over `inout SceneFile`), draws the result before saving ("a change that does not draw is not saved"), saves with the guarded save, re-applies or drops on `ChangedOnDisk`, and records one undo step. `Document.preview(_:)` makes the edit on a copy and draws it unsaved, which is how a drag is shown. A refused edit leaves its reason in `doc.notice`, shown in the window's bar. **(verified, `Document.swift`, `Sources/LivenAppCore/Editing.swift`)**

**[F04] The layout says which key holds a thing's place, size and tilt now.** `SceneLayout.Item.holders` is `Holders(place:size:tilt:)`, each `.rest` or `.move(index:address:)`, and nil while an act has the thing in motion; `isStill` asks the same of every group it is in. `Placing.current(_:_:)` reads a key from the shape, or from its template where the shape is `like` one and does not say it, and `Placing` writes the shape, never the template. `Placing` writes a gesture as a delta in the frame; nothing yet sets a key to a typed value. **(verified, `Sources/LivenKit/Layout.swift`, `Sources/LivenAppCore/Placing.swift`)**

**[F05] There are twelve kinds, and the engine lists their keys and nothing more.** `ShapeKinds.all` (`Sources/LivenKit/Shapes/Shape.swift`): `pill`, `page`, `mark`, `wave`, `crop`, `window`, `laptop`, `rect`, `disc`, `symbol`, `text`, `picture`, each with a name, a summary and its keys. What each key is (a colour, a number, a choice), its default, and which are required is only in each shape's `init`. Read from those:

| Kind | Keys, with the default the code gives | Required |
|---|---|---|
| `pill` | `color` (blue), `glyph` (none; `session` or `commit`), `word` (none) | |
| `page` | `color` (blue) | |
| `mark` | `state`: working, awaiting, done, background, idle, error | `state` |
| `wave` | `color` (white); fixed aspect, `size` is its width | |
| `crop` | `crop` (four numbers or a name in the bindings' crops), `span` (two seconds), `radius` (16), `grow_up` (0); fixed aspect | `crop`, `span` |
| `window` | `color` (blue), `radius` (30), `numeral` (none), `ink` (ink) | |
| `laptop` | `color` (gray), `screen` (ink), `tip` (0.24, from 0 to 0.6) | |
| `rect` | `color` (blue), `radius` (24) | |
| `disc` | `color` (blue) | |
| `symbol` | `name`, `color` (white), `weight` (bold; regular, medium, semibold, bold, heavy, black) | `name`, an SF Symbol that exists |
| `text` | `text`, `color` (white) | `text` |
| `picture` | `path`, a file that reads as an image; fixed aspect | `path` |

`docs/liven.md` lists `rect, disc` together with `color, radius`, but `ShapeKinds` gives `disc` only `color`, and `Scene` refuses a key the kind does not list, so a `disc` with `radius` does not read. **(verified, `Shapes/*.swift`, `Scene.swift` line 269)**

**[F06] The keys every shape, group and prop's use takes are fixed lists.** `Scene.shapeKeys`: `kind`, `like`, `id`, `at`, `corner`, `size`, `tilt`, `index`, `shadow`, `in`, `on`, and the acts `fly`, `appear`, `move`, `tuck`, `exit`, `blink`, `type`. `Scene.groupKeys`: `at`, `tilt`, `scale`, `in`, `on`, `fit`, `fly`, `appear`, `move`, `exit`, `blink`. A prop's use takes `prop`, `id`, `with` and the group's keys (`Props.useKeys`); the params a use may set are the prop file's `[params]`, and the prop file is `props/<name>.toml` beside the scene, which `SceneFile` reads like any other. Every shape needs `size`, and `at` unless it has `corner` or `on`. **(verified, `Scene.swift`, `Prop.swift`; that the app passes no props folder of its own is read from `SceneLoad.open`)**

**[F07] Each act's keys, defaults and requirements are in one place.** `Scene.init`: `fly` (`land` required; `from` or `from_at` required; `flight`, `spin`, `scale` 1, `fade` 0); `appear` (`at` required; `dur`, `scale` 0.72); `move` (`at` required; `stagger`, `dur`, `to`, `size`, `scale`, `tilt`, `morph`, `fade`, `gone`, `arc`; a group's takes no `stagger`, `size` or `morph`); `tuck` (`cell` required; `at`, or a beat named `snap`; `stagger`, `dur`, `fit` rect, width or box, `light`); `exit` (`at` required; `dur`, `by` [0, 0], `fade` true); `blink` (`at` required; `on` 0.5, `off` 0.4, `count` 3, `stay` true); `type` (`at` required; `cps` 20 or `dur`, not both; a `text` shape only). Where both `fly` and `appear` are written, `fly` is read and `appear` silently ignored. A shape in a group cannot `tuck`. Durations left out come from the style's `[motion]`. A time is seconds, a beat's name, or a beat and an offset (`"snap+0.3"`). **(verified)**

**[F08] A shape that never leaves needs `end`, and a new scene has none.** `Scene.init` throws "never leaves … so the scene has no end: give `end` at the top of the file" for any shape with no `tuck`, no `exit`, no `move` with `gone` and no `blink` with `stay = false`, unless the file says `end`. File ▸ New writes `size` and `fps = 30` only (`SceneText.new`). So a plain shape appended to a new scene does not read, and [F03] would refuse the edit. **(verified by reading; not run)**

**[F09] A `crop` needs a capture and a `picture` needs a file.** `Env.capture` throws when the bindings have no `source`, at the moment a frame is drawn, not when the scene is read; the app's check before a save reads the scene and draws no frame (`SceneLoad.draw`), so a `crop` added with no capture would save and then fail on every frame. `Picture.init` throws when its `path` does not read. `Env.bindings` (cells, crops, `source`) is public, and holds the scene's `[cells]` too. **(verified by reading; not run)**

**[F10] `SceneFile` has all but one of the edits.** `set` changes a value or adds a missing key, and writes a `[(String, Any)]` as an inline table with its keys in the order given; `remove` takes a key away; `insert` adds an element to an array; `append` adds a `[[shape]]` after the last, with its keys in order; `note(at:)` and `setNote(_:at:)` read and write the comment lines above a table that has a header of its own, which a `[[shape]]` entry and a `[group.<name>]` both have. `set` refuses to replace a table ("set its keys one by one"). The scenes on hand write a lone move as `move = { … }` and several as `move = [ … ]`; nothing turns the one into the other, so a second move cannot be added to a shape that has one. **(verified, `SceneFile.swift`; the two forms from `Examples/` and `Tests/LivenKitTests/Fixtures/vids/`)**

**[F11] A colour is a role's name or six hex digits.** `Style.hex` takes a palette role or a string starting `#`; `rgb` reads `rrggbb` and no alpha. `Style.palette` is public: the built-in look has blue, amber, green, red, gray, white, ink, orange, yellow, teal, violet, pink, and `-dark` tones that a page's fold uses. **(verified, `Style.swift`, `Easing.swift`)**

**[F12] Phraso's pane code is AppKit, and its controls are small and self-contained.** `/u/src/phraso/Sources/PhrasoApp/StyleViews.swift`: `enum Pane` (width 270, margin 16, content 238, control row 24, row gap 9, title 13 from the pane's top and 12 above the first control, 13 below the last, field 50, wide field 65, stepper gap 3, colour well 66 × 23, slider 151, 13 pt labels, 13 pt semibold titles, 11 pt captions, the sidebar's grey as 0.925 white in light and 0.17 in dark, and the width of an always-shown scroller); `PaneStack`, `LabelRow`, `SliderRow`, `Captioned`, `CheckTitle`, `ValueField` (the unit inside the field, a stepper, Up and Down stepping by one and by ten with Shift), `Segments`, `ColorWell`, `FlipButton`, `AngleDial`, `RoundedWell`, `FlippedView`, and the `Refreshing` and `Enabling` protocols. Each control takes a `get` and a `set` closure. The inspector is one `NSStackView` of panes with 238 pt separator rules between them, in a scroll view. `ContentView.swift` pins the sidebar to the window's right edge at `Pane.width + Pane.scroller` behind a 1 pt separator. Phraso's document publishes its style through Combine, and its controls write the style in memory on every tick. **(verified)**

**[F13] How a typed space gets past Playback's Space key is not established.** Playback ▸ Play has the key equivalent Space with no modifier (`LivenApp.swift`). `TransportView.swift` says none of its controls takes the keyboard "so Space and the arrows always reach the Playback menu". Phraso marks its name field `TypesSpaces`, which suggests the same collision was met and handled there. I did not find what lets the prompt's text view take a space, nor run it. **(not verified)** *Established while building the fields, by running the app:* a key with no modifier goes to the text being typed before the menu is asked, so Space types a space in a field and in the prompt with nothing done for it. An arrow, Home and End are function keys, which the menu is asked about first: with a shape selected, ← in a field nudged the shape. So the Playback items on those four keys are disabled while text has the keyboard (the controller's `validateMenuItem`), and the keys then reach the text, in the inspector's fields and in the prompt alike.

---

## Decisions {#decisions}

**[B01] The pane is 270 pt at the window's right, the full height of the window.** A 1 pt separator, then the inspector at `Pane.width` plus the scroller's width where scrollers always show; the canvas, the transport and the prompt keep everything to its left [F01], [F12]. A new window is 270 pt wider than it is now, and the minimum content width rises by the same. View ▸ Hide Inspector (⌥⌘I, Keynote's key) takes it away and gives the canvas the width; whether it is shown is kept in the defaults, for all windows. **My call**: full height, as Keynote's sidebar is, rather than beside the canvas only; the prompt loses 270 pt of width it does not need.

**[B02] The measurements and the controls are copied from Phraso into this repo.** `enum Pane` and the controls of [F12] are brought into `Sources/LivenApp/` by copying, not by a dependency: nothing is fetched to build, and Phraso is another repo. They are changed only where Liven differs: no Combine, and a control's `set` is a saved edit, not a write to memory [B05]. A measurement Phraso does not have is taken there, with its tool, and written down here (`briefs/liven-brief.md`, [B14]).

**[B03] The inspector is one scrolling column of panes, chosen by what is selected.** No tab bar. **My call**: Keynote splits Format, Animate and Document across tabs; Liven has too few fields per thing to need that, and Phraso's single column is the thing the user pointed at. From the top:

- *Nothing selected*: the document pane [B12].
- *One shape*: a title (the kind, with its address and `like` in caption type), the kind's own fields [B06], Arrange [B07], Acts [B09], Note [B11].
- *One group*: a title (the group's name), Arrange, Acts, Note.
- *One prop's use*: a title (the prop's name), its params [B08], Arrange, Acts, Note.
- *Several things*: a title ("3 shapes"), and the fields they share [B13].

At the head of the column, above whichever of these shows, is the Insert pull-down [B14].

**[B04] The window's controller tells the inspector, and the inspector asks the document.** The controller hands the inspector the selection, the layout at the playhead and the document whenever any of the three changes: a reload, a click, a step of the playhead [F02]. The inspector rebuilds its panes when what is selected changes kind or count, and otherwise only refreshes its controls (`Refreshing`), so a field being typed in keeps its text unless its value changed from elsewhere. While the scene plays, the inspector does not follow the playhead; it refreshes when playback stops. **My call**: closures and no Combine, as the rest of the app is written [F02].

**[B05] A field is one edit, saved at once, through the path a gesture uses.** `Document.perform` [F03]: one `Edit` named for Undo by what it changed ("Color", "Radius", "Fly", "Note"), one save, one undo step, `needs` set to the thing's address. A typed field commits on Return, Tab or leaving the field; a pop-up, a checkbox and a segment commit on the click. A slider, the angle dial and a held stepper show the change with `Document.preview` while the mouse is down and save once when it comes up, as a drag on the canvas does (`briefs/liven-editing-brief.md`, [B08]). An edit the engine refuses (a symbol that does not exist, a beat nobody named, an `id` already taken) is not saved; the bar says why in the engine's words and the field goes back to what the file says. There is no validation of the inspector's own beside the ranges of its numeric fields: the engine's reading is the one rule. The canvas takes the keyboard back when a field is left.

**[B06] What a kind's fields are is one table in `LivenAppCore`, checked against `ShapeKinds.all`.** For each kind, each of its keys with a label, a control and the engine's default [F05]:

| Kind | Fields |
|---|---|
| `pill` | Color; Glyph (None, Session, Commit); Word |
| `page` | Color |
| `mark` | State (the six) |
| `wave` | Color |
| `crop` | Crop (a pop-up of the bindings' crop names, or four numbers); Span (start and end, seconds); Radius; Grow Up |
| `window` | Color; Radius; Numeral; Ink (a colour) |
| `laptop` | Color; Screen (a colour); Tip (a slider from 0 to 0.6, by hundredths) |
| `rect` | Color; Radius |
| `disc` | Color |
| `symbol` | Name; Color; Weight (the six) |
| `text` | Text; Color |
| `picture` | Path, with Choose… |

A test holds that the table names every key of every kind in `ShapeKinds.all` and no other, so a kind added to the engine fails it until its fields are written. An optional key the file does not say is shown at the engine's default, greyed as a placeholder, and is written only when it is changed; a text field emptied, or a pop-up set to None, removes an optional key. A value that comes from the shape's template is shown, and a change is written on the shape (`briefs/liven-editing-brief.md`, [B07]). **My call**: the table lives in the app, not in `ShapeKind`. The engine stays free of labels and controls and `vids` sees no change; the cost is that each default is written twice, once in the shape's `init` and once here, and nothing checks that the two agree.

**[B07] Arrange shows the keys that hold the thing now, in those keys' own terms.** Three panes on Keynote's layout: Position (X and Y, 65 pt fields, names beneath), Size (Width and Height), Rotate (the dial and Angle). Each shows what the file says in the key the layout names as the holder at the playhead [F04], and a caption names that key where it is not the resting one ("corner", "move 2 · to"). So X and Y are `at`, or `corner`, or the `to` of the move the thing stands at the end of; a child's are in its group's space, and a thing placed `on` a part shows its offset. Size is `size`, with Height greyed and computed where `size` is one number; for a group it is one Scale field, or Fit where the group has `fit`; after a move that scales, the move's Scale. Angle is `tilt`, or the move's. A typed value is set whole, as a gesture writes it; Scale to hundredths. While the thing or a group it is in is in motion at the playhead the three panes are greyed under one line saying so, as the canvas refuses the drag. Under Arrange for a shape: ID (a text field), Shadow (a checkbox, on unless the file says otherwise), and In and On as plain text. **My call**: `in` and `on` are shown and not changed here; changing either changes the space every coordinate of the thing is written in, and re-writing those is the kind of re-layout the app does not do for its author. **As built**: the dial's handle points up at 0 and turns clockwise, as `tilt` does and as the canvas's tilt handle stands, where Keynote's starts at the side and turns the other way; a thing with one move has the caption "move · to", and the number is said only where it has several ("move 2 · to"); a move its template gives is shown and a typed value is refused in the bar, as the canvas refuses the drag; the edits are named Move, Resize and Rotate, the canvas's names.

**[B08] A prop's use shows the params its prop declares.** One row per name in the prop file's `[params]`, read with `SceneFile` from `props/<prop>.toml` [F06], the prop's default as the placeholder and the use's `with` value as the field. Each is a text field: what is typed is written as a number when it reads as one and otherwise as a string, which covers a colour's name, a beat's name and a count. **My call**: a prop does not say what type a param is, so the field does not guess; a typed colour pop-up waits until props declare types, which is stage 7's to say.

**[B09] Acts are rows that open, one per act the thing has, in the engine's order.** Each row is a disclosure triangle, the act's name, its time as written ("fly · 0.18", "move · sessions"), and a remove button; opening it shows that act's keys as fields on the pane's rows [F07]. Several moves are several rows, "move 1", "move 2", in file order. An Add Act pull-down under the rows lists the acts the thing may take and does not have: `move` always; `fly` and `appear` only when it has neither, since the engine reads one and ignores the other; `tuck` only for a shape in no group and only when the scene has cells; `type` only for a `text`; a group's list is `fly`, `appear`, `move`, `exit`, `blink`. A time field is a text field holding what the file says, a number or a beat with its offset, and writes a number when the text is one. An act's optional key is shown at its default as a placeholder, a style's `[motion]` duration included, and written only when changed. Which rows are open is kept while the selection stands. An act that the thing's template gives is shown greyed with "from template `<name>`" and is not changed here, as the canvas does not change a template's move.

A new act is written with the keys it needs to read and nothing else, at the playhead's time to two places, as an inline table on the shape:

| Act | Starting keys |
|---|---|
| `fly` | `land` = the playhead, `from = [-400, 0]` |
| `appear` | `at` = the playhead |
| `move` | `at` = the playhead |
| `tuck` | `cell` = the first cell by name, `at` = the playhead |
| `exit` | `at` = the playhead |
| `blink` | `at` = the playhead |
| `type` | `at` = the playhead |

**My call**: the starting keys above, and the playhead as the time, so that adding an act where one is looking makes it happen there.

**As built**: every key of an opened act is a text field, a pair typed as `x, y` and a move's `size` as one number or two, and an on-or-off key (`morph`, `gone`, `light`, `fade` of an exit, `stay`) is a checkbox, written only where it is not what the engine reads anyway. A required key emptied is left as it is. An edit is named for the act and the key ("Move To"), an added act "Add Move" and a removed one "Remove Move". Adding an act opens its row. A lone move stays "move"; with a second the rows are "move 1" and "move 2". An act written under a header of its own is not removed here: `SceneFile` refuses it and the bar says so. Add Act does not offer `move` to a shape whose template gives its moves: the engine reads a shape's table into its template's, so a move written on the shape would change the template's move for that shape and not follow it; another is added in the text.

**[B10] `SceneFile` gains one edit: a lone table made the first of a list.** To add a second move to a shape that has `move = { … }` [F10], the file's `{ … }` is wrapped as `[{ … }]`, its characters untouched, and the new move inserted after it. A move written under a header of its own is left alone, and Add Act says a second move there is added in the text. The edit comes with `SceneFile`'s kind of test: the text before and after, and the round trip over the fixture corpus unchanged. It touches no drawing code; the frame gate is run all the same, since `LivenKit` changed. **My call**: one small edit in the engine's file reader, rather than removing the key and writing it again, which would drop a trailing comment on the line.

**[B11] The note is a text view under the acts.** For a shape, a group or a prop's use: the comment lines above its table, as `note(at:)` gives them, in a multi-line field four lines tall that grows to eight. Leaving the field, or ⌘Return, saves it with `setNote` as one edit named "Note"; emptying it removes the note. The file's opening comment belongs to no table [F10] and is not shown anywhere in the inspector.

**[B12] With nothing selected the inspector shows the document.** One pane, "Document":

- **Canvas**: the pop-up of `CanvasSizes.all` with Custom, as File ▸ New's and Format ▸ Canvas Size's has, and Width and Height fields under it; choosing or typing sets `size` through `SceneText.setSize`, adding the key where the file relied on the default. The shapes are not moved (`briefs/liven-editing-brief.md`, [B03]). Format ▸ Canvas Size stays.
- **Frame Rate**: a field with a stepper, 1 to 120, writing `fps`.
- **End**: a time field. Where the file says `end` it shows it; where it does not, the scene's computed length is the placeholder, and typing writes `end`. Emptying it removes the key, which the engine refuses where a shape never leaves [F08], and the bar says so.
- **Length**, in caption type: the seconds and frames the scene now runs.
- **Style**: the style's name as plain text, and "built-in" or the style file's name beside it. Not editable here: the style editor is stage 6.

For a scene the app cannot write (a `.json` scene, the `pile` choreography, a file that does not read as it stands) the pane shows what it can and every control is greyed, with one line saying why.

**[B13] Several things selected show the fields they share, and nothing else.** A field is shown when every selected thing has that key with the same control: `color` across a pill and a rect, X across anything held by the same kind of key. Where the values differ the field is empty with "Multiple" as its placeholder; a value set is set on every one, as one edit and one undo step. Arrange is shown when every one stands still and is held at rest, and is otherwise greyed. Acts, the note and a prop's params are for one thing at a time. **My call**: sharing is by key and control, not by kind, so mixed selections still share their colour.

**As built**: for several things every shared field but a colour and a choice is a text field, so that it can stand empty over "Multiple"; the colour and choice pop-ups gain a "Multiple" item that shows when values differ and changes nothing when chosen. Arrange for several is X, Y, Width, Height and Angle: X and Y where every one is held by the same key, Width where every one has a size, Height where every size is two numbers; a group's scale is not shared. While any one is in motion or stands at the end of a move the fields are greyed under one line saying so. A prop's params are listed by name, since `SceneFile` gives a table's keys without their order, and a `with` emptied of its last param is removed. A prop's use takes a group's acts.

**[B14] Insert adds a shape of any kind at the frame's centre, selected.** An Insert menu in the menu bar, after Edit, and the same items on a pull-down at the head of the inspector: one item per entry of `ShapeKinds.all`, in its order, built from the list so that a new kind appears without another edit, its summary as the tooltip. Choosing one appends a `[[shape]]` after the last (`briefs/liven-editing-brief.md`, non-goals: no insert at place n), so it draws over everything, and selects it at the top level whatever group was entered. It is one edit, "Insert Rect" and so on. The keys are written in this order: `kind`, the kind's own, `at`, `size`. `at` is the frame's centre, whole. The starting keys, with sizes as they are on a frame whose shorter side is 1080 and scaled by the shorter side over 1080 on any other, rounded whole:

| Kind | Starting keys beside `kind` and `at` |
|---|---|
| `pill` | `color = "blue"`, `word = "Label"`, `size = [440, 116]` |
| `page` | `color = "blue"`, `size = [300, 380]` |
| `mark` | `state = "working"`, `size = 160` |
| `wave` | `color = "white"`, `size = 200` |
| `crop` | `crop` = the bindings' first crop by name, `span = [0, 1]`, `size = 600` |
| `window` | `color = "blue"`, `size = [640, 420]` |
| `laptop` | `size = [860, 600]` |
| `rect` | `color = "blue"`, `size = [400, 240]` |
| `disc` | `color = "blue"`, `size = [300, 300]` |
| `symbol` | `name = "star.fill"`, `color = "white"`, `size = [240, 240]` |
| `text` | `text = "Text"`, `color = "white"`, `size = [400, 120]` |
| `picture` | `path` = the file chosen, `size` = the picture's width in pixels, or six tenths of the frame's width if that is less |

Colours are written even where they are the default, so the new shape's table shows what there is to change. Insert ▸ Picture opens a panel for an image first and writes its path relative to the scene's folder where the file is under it, and whole otherwise; cancelling the panel inserts nothing. Insert ▸ Crop is offered only when the scene's bindings have a capture and at least one named crop, and is otherwise greyed with a tooltip saying to choose bindings [F09]. **My call**: every row of the table, the scaling by the shorter side, and the two gated kinds.

**[B15] Insert writes `end` where the file has none.** A shape with no act never leaves, and a scene with such a shape and no `end` does not read [F08]. So when the file says no `end`, the same edit sets `end` to the scene's present length where that is more than one frame, and to 4 seconds otherwise; a scene that reads now reads after, at the same length. **My call**: 4 seconds for a scene that has nothing in it yet, and writing `end` on every Insert that finds none, rather than only when the insert would otherwise fail, so the rule is one sentence.

**[B16] A colour is chosen by role, with the colour panel for anything else.** A colour field is a pop-up of the style's palette roles, each with a swatch of its colour in the style the scene is drawn in, in name order, without the `-dark` tones; and under a rule, Custom…, which opens the colour panel and writes `"#rrggbb"`. A value that is already hex shows as Custom with its swatch. There is no alpha: the engine reads none [F11]. **My call**: a pop-up, not Phraso's colour well, since a Liven colour is a name the style gives meaning to, and a role chosen keeps following the style where a hex value does not.

**[B17] Text fields in the inspector take every key a word needs.** Word, Text, Numeral, a symbol's Name, an ID and the note are words: Space types a space and does not play, and the arrows, Home and End move the insertion point and do not step frames or nudge. How the prompt's field already manages this is not established [F13]; the arc finds out and does the same, or marks the fields as Phraso does (`TypesSpaces`). In a number field, Up and Down step the value, as Phraso's do.

**[B18] The arc is proven as the canvas was.** In `LivenAppCore`, without a window, tested against the text of real examples before and after: the field table's coverage of `ShapeKinds.all` [B06]; that each kind's starting keys, appended to File ▸ New's scene at two sizes, give a scene that reads, and for every kind but `crop`, that draws frame 0 (`picture` against a fixture image, `crop` against fixture bindings and read only) [B14], [B15]; each act's starting keys on a shape and on a group [B09]; what a typed position, size and angle write for a thing at rest, at a corner, in a group, on a part and at the end of a move [B07]; what a shared field writes across a mixed selection [B13]; the note's round trip [B11]. In `LivenKit`, the wrap edit's tests [B10], and `./check-frames` at `1149 frames, 0 differ`. Then the app, built with `Scripts/bundle-app.sh` and driven: a new half-width scene, a shape of every offered kind inserted, a colour and a word changed with the file's diff showing one value each and every comment in place, an act added and removed, a note written, each undone back to the original bytes, and a space typed into a word while the scene does not start playing [B17].

---

## Open Questions {#open-questions}

Nothing here blocks the arc. These are the calls made above without the user, each standing unless they overrule it:

- **[B01]** The pane runs the full height of the window, and View ▸ Hide Inspector is ⌥⌘I, remembered for all windows.
- **[B03]** One scrolling column, no tabs.
- **[B04]** Closures, no Combine; the inspector holds still while the scene plays.
- **[B06]** The table of fields and defaults lives in `LivenAppCore`, not in the engine's `ShapeKind`, at the cost of each default being written twice.
- **[B07]** `in` and `on` are shown and not changed in the inspector.
- **[B08]** A prop's params are untyped text fields.
- **[B09]** A new act starts at the playhead with only the keys it needs; a template's act is shown and not changed.
- **[B10]** `SceneFile` gains the wrap edit; a second move on a move written under its own header is left to the text.
- **[B13]** A mixed selection shares fields by key and control.
- **[B14]** The starting keys of all twelve kinds, their sizes scaled by the frame's shorter side, Picture behind a file panel, Crop only with a capture.
- **[B15]** Insert writes `end` where there is none, 4 seconds for an empty scene.
- **[B16]** A colour is a pop-up of roles with Custom…, not a colour well.

One thing found on the way that is not this arc's to settle: `docs/liven.md` gives `disc` a `radius` that `ShapeKinds` refuses [F05]. An ellipse has no corner radius, so the doc is what is wrong; the arc corrects that row when it edits the doc.

---

## Non-goals {#non-goals}

- **Sound.** Liven has none (`briefs/liven-viewer-brief.md`).
- **SwiftUI, or Combine.** AppKit and Core Graphics, the repo's rule; closures, the app's habit [B04].
- **A dependency on Phraso.** Its pane code is copied [B02].
- **Phraso's Python tool for reading Keynote's nibs.** No Python here (`briefs/liven-brief.md`, [B14]).
- **Tabs in the inspector.** [B03].
- **The timeline.** Acts are rows with fields here; bars to drag, beats on a ruler and the `[beats]` table as something to edit are the third arc (`briefs/liven-editing-brief.md`, [B12]).
- **Editing the style.** The document pane names it; the style editor is stage 6.
- **Changing a shape's kind, its template, or which group or part it is placed in.** Each re-reads every other key of the shape; they are done in the text or by the prompt [B07].
- **Editing a template, or a prop's own shapes.** A change is written on the shape; a prop's file is the prop's (`briefs/liven-editing-brief.md`, [B05], [B07]).
- **Inserting a prop, a group, or a shape into a group.** Insert makes a shape at the top level; props come in with the library, stage 7.
- **Insert at a place in the draw order.** A new shape goes last and Arrange moves it.
- **Alpha in a colour.** The engine reads none [F11].
- **Validation beside the engine's.** A value the scene does not read with is refused by the edit path, in the engine's words [B05].
- **A Save command or unsaved fields.** Every field saves (`briefs/liven-editing-brief.md`, [B08]).

---

## Exit {#exit}

**An arc, the second of stage 5's three**: the inspector. Its shape, as raw material, in an order that leaves the app working after each: the pane's measurements and controls brought over from Phraso and the window laid out with the pane, the separator and View ▸ Hide Inspector [B01], [B02]; the controller telling the inspector of the selection, layout and document, and the document pane on it [B04], [B12]; the field table with its coverage test, the colour pop-up, and a single shape's kind fields through the edit path [B05], [B06], [B16], [B17]; Arrange, with what a typed value writes [B07]; Insert with the starting keys and `end` [B14], [B15]; the note [B11]; the wrap edit in `SceneFile`, then the acts as rows with Add Act [B10], [B09]; a group, a prop's use and several things selected [B03], [B08], [B13]; then the tests and the run of [B18], with `./check-frames`.

`docs/liven.md`'s section on the app gains the inspector and Insert, and its `disc` row is corrected; `CLAUDE.md`'s layout names the new files; `briefs/overture-app-brief.md`'s status says the inspector landed and the timeline is next. The timeline is opened afterwards on a brief of its own.

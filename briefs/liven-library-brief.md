<!-- brief-skeleton v1 -->

# The library: props, styles and scene templates kept in one place, used by dragging, made from a selection, and a folder of scenes exported in one go

**Purpose:** Liven.app can make one scene well, but nothing made in it can be found again: a prop exists only as a file beside the scene that uses it, a style only in a folder set by hand, a scene worth starting from only as a file to copy, and each scene is exported one window at a time in two formats that suit Final Cut alone. Stage 7 gives the app a library, the ways into and out of it, and export for many scenes and more places.

---

## Purpose {#purpose}

This is stage 7 of the app's plan (`briefs/overture-app-brief.md`, Exit: "The library and batch export [B08], [B11], [B12]"), whose Status ends: "Next is stage 7 … on a brief of its own." Stages 1 to 6 and the prompt have landed. The decisions it builds are that brief's:

> **[B08]** … **Library**: props, styles and scene templates; drag one in, save the selection as a prop.

> **[B11] A document carries what it needs to draw.** Size, frame rate, background and style are in the file; a prop or style it uses is named from the library or embedded. The argument is [B01]: a graphic used elsewhere must not depend on a folder in `vids`.

> **[B12] Export is PNG for stills and ProRes 4444 with alpha for motion, with a batch export for a folder of scenes.**

The user, opening this brief on 2026-11-21, named four things: a library of props, styles and scene templates; dragging one into a scene; saving a selection as a prop; and exporting a folder of scenes in one go. Three questions the earlier briefs left open were the user's to decide, and were put to them with a recommendation each before this was written:

- **Where the library lives:** "A folder I choose", over Application Support and over each project's repo.
- **Whether a prop's insides can be edited in the app:** "Yes, in its own window", over editing in place inside a scene and over text and the prompt only.
- **Which export formats beyond PNG and ProRes 4444:** "H.264 MP4 and HEVC with alpha", without GIF.

For everything else the user asked that no question be put: each open choice below is taken as recommended and marked **(my call)**, and those calls are listed again at the end.

---

## Evidence {#evidence}

**[F01] Styles come from one folder set in the app, and none is set on this Mac.** `Settings.stylesFolder` (`Sources/LivenAppCore/SceneLoad.swift`, the default `StylesFolder`) is chosen with File ▸ Choose Styles Folder…, in Settings ▸ General and as the last item of the Document pane's Style pop-up; `Styling.choices(in:)` lists its `<name>.toml` files and adds `tug · built-in`. `defaults read com.kocienda.liven StylesFolder` finds no value. Save as New Style… opens in that folder, or beside the scene where there is none, and a style saved elsewhere is named by a path read from the scene's folder (`Styling.reference`, `Style.load`). **(verified)**

**[F02] The app has no props folder: a prop is `props/` beside the scene, always.** `OpenOptions` holds `styles` and `bindings` and says "Props are always `props/` beside the scene, the engine's default"; `SceneLoad.open` and `draw` pass no `props:`. The engine takes one (`loadDrawing(…props:)`, `Env.props`, `liven --props <dir>`) and otherwise reads `env.folder/props/<name>.toml` (`Sources/LivenKit/Prop.swift`, line 33). **(verified)**

**[F03] A prop is a file of `params`, `template` and `shape`, expanded into a group where its use stands.** `Props.expand` refuses any other top-level key, so a prop file holds no `[group.*]`, no `[beats]`, no `size` and no `[style]`. A prop's shape may not say `id`, `in`, `on`, `prop` or `tuck` (`Props.refused`), so a prop cannot hold a group or another prop. A use is a `[[shape]]` entry with `prop`, optional `id` and `with`, and a group's keys. A param is used as `$name`; a prop does not say a param's type. Times inside a prop are the scene's, and a beat is "usually handed in as a param" (`docs/liven.md`, "Props"). **(verified)**

**[F04] The only prop that exists is `Examples/props/phone.toml`.** `vids` at `/u/vids` has no `props` folder to four levels, and no scene under `videos/` says `prop =`; its `videos/vhome/chirp.toml` is still the flat original. So no posted Short's frame is drawn through `Props.expand`. **(verified by `find` and `grep`)**

**[F05] A picture inside a prop is read from the scene's folder, not the prop's.** `Sources/LivenKit/Shapes/Basic.swift`, line 153: a `picture`'s `path` is absolute or appended to `env.folder`, the scene file's folder, whichever file the shape was written in. A prop that carries a picture therefore works only for scenes that happen to have the same file at the same relative path. **(verified)**

**[F06] In the app a prop's use is one thing with no way in.** `Selection` treats it as one item that a double-click does not enter; `SceneLayout` gives a prop file's shape no address (`Item.address` is nil, `use` says which entry placed it) and `SceneSchedule` gives it no row. The inspector shows the prop's name and a field per declared param, read from the prop file through `SceneFile` (`Params.declared`, `SharedPanes.swift`), which reads a prop file as it reads a scene. A prop file opened as a document is refused by the engine as a scene with a key it does not know. **(verified)**

**[F07] The window already redraws when a prop file changes.** `Env.sources` lists each prop file read, and the document watches every source (`Document.swift`, `Reload.watched`); `docs/liven.md` says the same of "its style, its props, its pictures, its bindings". **(read from the code and the doc; not re-run for this brief)**

**[F08] Delete, Duplicate and Arrange take `[[shape]]` entries and refuse a group.** `Arranging.entries` accepts only `shape[n]` addresses, because a group is a table whose shapes are entries spread through the file. `SceneFile` can `duplicate`, `delete`, `move` and `append` an entry and read its note; it has no call that gives an entry's text as written. **(verified)**

**[F09] The app has no drag and drop and no pasteboard use.** A grep of `Sources/` for `registerForDraggedTypes`, `NSDraggingInfo`, `performDragOperation` and `NSPasteboard` finds nothing; Edit ▸ Copy is the text system's. Insert adds a shape at the frame's centre as the last entry and writes `end` where the scene needs one (`Inserting`). **(verified)**

**[F10] File ▸ New writes two lines.** `SceneText.new` is `size` and `fps = 30`, saved where a panel says before it opens, since the app edits files and has no untitled document (`LivenApp.swift`, `newScene`). There is no notion of a scene to start from. **(verified)**

**[F11] One movie format, written by `AVAssetWriter`, and every export is of one open window.** `writeMovie` (`Sources/LivenKit/Output.swift`) writes `.mov` with `AVVideoCodecType.proRes4444`, Rec. 709 tags and BGRA frames with alpha, drawing a `fadeOut` into the frames. `writeFrames`, `writeFrame` and `Exporting.writeStills` write PNGs. Each takes a `WriteProgress` whose `false` cancels and removes what the call wrote. Export Movie…, Frames…, Frame… and Stills… act on the front window's drawing under `ExportSheet`; `liven render` and `liven still` take one scene. **(verified)**

**[F12] H.264 and HEVC with alpha are codecs of the same writer.** `AVVideoCodecType.h264` in an `.mp4` carries no alpha; `AVVideoCodecType.hevcWithAlpha` in a `.mov` does, and is what Keynote and Safari play as a transparent movie. H.264 wants even pixel dimensions; every size of `CanvasSizes.all` is even, a custom size may not be. Both encoders may run in hardware and are not promised to give the same bytes twice. **(from memory of AVFoundation; none of it was run here. What confirms it: writing a short scene in each and reading the frames back.)**

**[F13] The app opens a scene leniently and remembers bindings per scene path.** `SceneLoad.open` draws a cell the bindings do not name as a stand-in rect, where `liven render` refuses the scene; `Settings.bindings(for:)` gives the `.bind.json` chosen for a scene file. **(verified)**

**[F14] `vids` passes its own styles folder and is not touched by the app's settings.** `./check-frames` and `vid scene` give `--styles <vids>/styles/overture`; `liven` with no `--styles` looks for `styles/overture` under the working directory (`Sources/liven/main.swift`). The two styles there are `tug.toml` and `paper.toml`. **(verified)**

---

## Decisions {#decisions}

### The library

**[B01] The library is one folder the user chooses.** The user's call. It is set in Settings ▸ General and holds three folders: `styles/`, `props/` and `templates/`. The argument made for it: the originals are text files the user already keeps under version control (`styles/overture/` in `vids`, [F14]), a chosen folder can be a repository or not as the user decides, the app already works this way for styles [F01], and one library serves every project, which graphics "used in other places" need. Application Support (hidden, unversioned) and each project's repo (nothing shared) were the alternatives.

**[B02] The Library folder takes the Styles Folder's place.** **(my call)** Styles are looked up in `<library>/styles`. Choose Styles Folder… becomes Choose Library Folder… in the File menu, in Settings and in the Style pop-up. A `StylesFolder` value set before keeps working while no library is chosen; none is set on this Mac [F01]. The app creates nothing until asked: with no library the panel of [B03] says so beside a Choose… button, the open panel can make a new folder, and each of the three folders is made the first time something is saved into it. `liven` gains `--library <dir>`, which is `--styles <dir>/styles`; `--styles` and `--props` stay, so `vids` and `./check-frames` are unchanged [F14]. Bringing `tug.toml` and `paper.toml` into a library is a copy the user makes, or a link named `styles`.

**[B03] The library is a panel down the window's left side.** **(my call)** View ▸ Show Library (⌥⌘L) shows and hides it for every window, as the inspector's command does; it starts hidden. It has three sections, Props, Styles and Templates, each a grid of items with a picture drawn by the engine and a name: a prop drawn with its params' defaults in the scene's style, a style as its ground with its palette's colours, a template as its `poster` still where it names one and otherwise its last frame. The Props section has two parts: "This Scene", the `props/` beside the open scene, and "Library". The panel watches its folders, so a file a person or a model adds appears. It holds no state of its own: what it shows is what the folders hold.

**[B04] A prop is copied into the scene's folder; a style is named.** **(my call)** This is how [B11] of the earlier brief is met without changing where the engine looks [F02]. A prop is content: a scene that uses a library prop gets `props/<name>.toml` beside it, so it draws with `liven` anywhere with no option, it is versioned with its project, and a later change to the library's original does not move a graphic already made. A style is the opposite: it is named so that one change restyles every scene, which is what a style is for, so choosing a library style writes its bare name as today. A scene that must stand alone embeds its look: a button of the Style tab, Embed Style, writes every key of the resolved look as the scene's own `[style]` overrides and removes `style.name`, as one edit, and the test of it is that the scene draws the same frames with no styles folder given.

**[B05] The copy and the original are kept apart, and moving between them is asked for.** **(my call)** Dragging a prop from "Library" into a scene whose folder already has a prop of that name uses the scene's own and says so in the bar. Add to Library, on an item of "This Scene", copies it to the library; Update from Library, on a scene's prop whose bytes differ from the library's of the same name, copies the other way. Either asks before replacing a file that differs. Nothing syncs by itself.

**[B06] A picture a prop names is read from the prop's folder, and travels with the prop.** **(my call)** The engine reads the relative `path` of a `picture` written in a prop file from that file's folder instead of the scene's [F05]. Every copy of a prop, in either direction, carries the pictures it names to the same place relative to it. No posted Short uses a prop [F04], so no posted frame can change.

### Using it

**[B07] Dragging a prop onto the canvas writes one use where it is dropped.** The use is a `[[shape]]` entry with `prop` and `at`, the drop point in the frame, appended last so it draws over everything, and selected; the copy of [B04] is made first. It is one edit by the existing path, and it writes `end` by Insert's rule where the prop's shapes make a still a scene that moves [F09]. A double-click on a prop in the panel, and Insert ▸ Prop, add it at the frame's centre. Drag and drop is new to the app [F09]: the canvas takes a drag from the panel and a `.toml` prop file from the Finder.

**[B08] Dragging a style onto the window sets the scene's style.** It writes `style.name`, the edit the Style pop-up already makes, and the scene redraws. The scene's own `[style]` overrides stay, as they do when the pop-up chooses.

**[B09] A template is what a new scene starts from, and is not dropped into a scene.** **(my call)** A template is an ordinary scene file in `<library>/templates`. File ▸ New from Template… (and a double-click on one in the panel) asks where to save, copies the template there with the props it uses and their pictures, and opens it [F10]. File ▸ Save as Template… copies the open scene into `templates/` under a name, its props into the library's `props/`, and a style it names by path into `styles/` under a bare name, asking before replacing anything that differs. The rule both keep: a template in the library draws from the library alone, and a scene made from one draws from its own folder and the styles it names. The app draws a library template with the library's `props/` given as the props folder. Dropping a template on an open scene would be a merge of two scenes, whose beats, groups, names and sizes have no rule to meet by; it is refused with a line pointing at New from Template….

### Saving a selection as a prop

**[B10] Save Selection as Prop… replaces what is selected with one use of a new prop, and the scene draws the same frames.** Arrange ▸ Save Selection as Prop… asks for a name (a prop's name has no dot and no slash, [F03]) and whether to add it to the library as well, on by default where there is one. It writes `props/<name>.toml` beside the scene, then, as one edit, removes the selected entries and writes the use. Undo restores the scene and leaves the file, as Save as New Style does. The test of it: frames before and after compare equal for a selection whose entries stand together in the file.

**[B11] What may be saved, and how it is written.** **(my call)**
- **Loose shapes:** the prop's origin is the centre of the selection's box at rest. Each shape is copied as written, its note included, with `at` or `corner`, and the places its acts name, rewritten in the prop's space; the use says `at`, that centre. `SceneFile` gains a way to take an entry's text as written [F08].
- **One group:** its children become the prop's shapes as they stand, already in the group's space, and the group's own keys (`at`, `tilt`, `scale`, `on`, `fit`, its acts) become the use's. The `[group.<name>]` table goes, and the use takes the group's name as its `id`, so what was placed by that name still is.
- **Beats:** a prop's times are the scene's [F03], so each beat a saved shape names becomes a param of that name whose default is the beat's seconds now, and the use hands the beat in (`with = { chirp = "chirp" }`). No other param is made; the rest are added in the prop's window.
- **Templates:** a `[template.*]` a saved shape takes with `like` is copied into the prop file.
- **Where the use stands:** in the place of the last selected entry. Where entries that are not selected stood between the selected ones the draw order changes, and the bar says so.
- **Refused, each with its reason:** a selection holding a prop's use or a group inside a group, since a prop file holds neither [F03]; a shape with a `tuck`; a shape whose `id` something outside the selection is placed `on`. A loose shape placed `on` a part is written at the place it rests.

### Editing a prop

**[B12] A prop opens in a window of its own and is edited there.** The user's call. Edit Prop, on a use and in the panel's menu, and a double-click on a prop in "This Scene", open the prop file as a document. The argument made for it: a prop is shared, so a window of its own makes it plain that a change reaches every scene that uses the file, and each of those redraws because the app already watches prop files [F07]. Editing in place inside one scene was the alternative and is a non-goal.

**[B13] The engine draws a prop standing alone.** `LivenKit` gains a drawing made from a prop file: one use of it at the centre of a frame, with a layout and a schedule whose addresses are the prop file's own `shape[n]`, which a scene's layout does not give [F06]. That is what lets the existing canvas, inspector and timeline edit it through `SceneFile` and the one edit path with nothing new in them but what they are pointed at. **(my call)** on what stands around it: opened from a use, the prop is drawn in that scene's style, size and beats with that use's `with`; opened from the panel, it is drawn with its defaults in the built-in look on a frame fitted to its shapes, and a time that names a beat nothing supplies reads as 0 under a line saying so.

**[B14] What a prop's window has that a scene's does not.** **(my call)** With nothing selected the inspector shows Params: each name with its default, Add and Remove, a removal refused while a `$name` still uses it; renaming a param is done in the text, since the uses that hand it in are in scenes the window cannot see. A value written with a `$` shows the param's name, with a menu to bind the field to a param or to release it to a plain value, and a drag on it is refused in the bar, saying which param holds it. Nothing a prop's shape may not say is offered: no `tuck` in Add Act, no Prop in Insert, no `id`, no groups [F03]. The window's subtitle says it is a prop and how many scenes of its folder use it. **(my call)** The app takes a file for a prop when it is opened by Edit Prop or from the panel, when it sits in a folder named `props`, or when it has `[params]`; a file of bare `[[shape]]` entries opened from the Finder is a scene, which it also is.

### Export

**[B15] Two movie formats are added: H.264 in an `.mp4`, and HEVC with alpha in a `.mov`.** The user's call, with no GIF. H.264 plays everywhere the graphics may go and has no alpha; HEVC with alpha is the small transparent movie Keynote and Safari play; both come from the writer the engine already uses, so nothing is fetched [F11], [F12]. `writeMovie` takes a format that defaults to ProRes 4444, so what it writes today is unchanged. Export Movie…'s panel gains a Format pop-up, remembered between exports, and `liven render --movie` gains `--codec prores|h264|hevc`.

**[B16] What H.264 does with transparency, and how the two are tested.** **(my call)** An H.264 movie is drawn on the style's ground colour wherever the frame is transparent, a ground of pattern `none` and a `fadeOut` included, and a frame with an odd side is refused with the reason [F12]. There is no bitrate control: one quality is chosen in the arc by looking at type and thin lines at HD. The encoders are not held to bytes; a test writes a short scene, reads frames back, and holds them to the drawn frames within a tolerance, and holds the HEVC movie to having alpha. [F12] is from memory, so the first thing done is the check it names.

**[B17] Export Folder… writes every scene of a folder in one go.** File ▸ Export Folder… asks for a folder of scenes, a folder to write into, and what to write for each scene: a movie in one of the three formats, the frames, or the named stills with Export Frame's Size and Background. **(my call)** on the rest:
- **Which files:** every `.toml` and `.json` directly in the folder that reads as a scene, by name; folders within it are not entered, so `props/` is passed over, and a file that is no scene is listed as skipped.
- **Names:** `<scene>.mov` or `<scene>.mp4`, a folder `<scene>/` of frames, `<scene> <still>.png`, as the single exports name them [F11]. A scene of one frame asked for a movie or frames is written as `<scene>.png`.
- **Strictness:** each scene is drawn as `liven render` draws it, with the library's styles and the bindings remembered for it, not leniently [F13], so a scene that needs a cell no bindings give fails instead of exporting a stand-in.
- **Failures and Cancel:** a scene that fails is noted in the engine's words and the rest go on; the sheet shows the scene and its frames as they are written and ends in a list of what was written, skipped and failed. Cancel removes the file under way and keeps the scenes already finished, since each is whole.
- **Replacing:** files already there under those names are replaced after one confirmation that says how many.

**[B18] The command can do what the app does.** `liven export <folder> --out <dir>` with `--movie`, `--frames` or `--stills`, `--codec`, and `still`'s size and ground options, writes the same files; the walk over a folder lives in `LivenKit` so both call it, and a test holds the app's result to the command's, as earlier stages held each export.

### Across all of it

**[B19] Every change to a scene or a prop is one edit by the existing path.** A dropped prop, a dropped style, Embed Style, the scene's half of Save Selection as Prop and every gesture in a prop's window go through `Editing` and `SceneFile`: only what is named changes, every comment stays, it is saved at once and undone to the file's bytes. Files the app creates or copies (a prop, a template, a library copy) are not undone; the edit that followed them is.

**[B20] The posted Shorts' frames do not move.** The engine changes are additive or reach nothing posted: a picture's folder inside a prop [F04], a prop drawn alone, a movie format that defaults to today's, a walk over a folder. `./check-frames` must print `1149 frames, 0 differ`.

**[B21] AppKit and Core Graphics only, nothing fetched, and `docs/liven.md` says each thing as it lands.** "Props" (a picture's folder), "The app" (the library, dragging, Save Selection as Prop, a prop's window, templates, Export Folder…, the formats) and the command's usage change; `CLAUDE.md`'s layout and the earlier brief's Status follow when the stage lands. The app's bundle carries the reference, so the prompt's AI can use a prop from `props/` or write one.

---

## Open Questions {#open-questions}

None that this stage waits on. Two carried from the earlier briefs are untouched by it and stay the user's: what open source asks of the Tug-shaped parts (the three Tug shapes, the built-in look named `tug`, the `styles/overture` default of `liven`, which [B02] leaves in place), and what `pile` becomes.

---

## Non-goals {#non-goals}

- **Application Support, or each project's repo, as the library's home.** Put to the user and passed over [B01].
- **Editing a prop in place inside a scene.** Put to the user and passed over [B12]: an edit made while looking at one scene would change every other scene that uses the file without saying so.
- **GIF, and any format the Apple writers do not give.** Put to the user and passed over [B15]: 256 colours and one-bit transparency need choices of palette, dithering and size the others do not. JPEG, PDF and WebM were not asked for.
- **The engine looking for a prop in the library.** Considered and rejected [B04]: a scene would then draw only on a Mac with that library set, which is what the earlier brief's [B11] rules out.
- **Syncing a scene's props with the library's.** Copies move when asked [B05].
- **Dropping a template into an open scene, or merging two scenes** [B09].
- **Groups or props inside a prop.** A prop file holds neither [F03], and Save Selection as Prop refuses a selection that would need them [B11].
- **Detaching a prop's use back into plain shapes.** Not asked for; a prop is changed in its own window.
- **Typed params.** A prop does not say what a param is [F03]; the Params pane writes a number where one is typed and text otherwise, as a use's fields do.
- **A bitrate or quality control for the new formats** [B16].
- **Exporting folders within the folder, or choosing scenes one by one in the batch** [B17].
- **Moving `vids`' styles or changing `vid scene`.** `vids` keeps its own `--styles` [F14].
- **Sound, and SwiftUI, anywhere.**

---

## Exit {#exit}

**An arc**, in this repo alone. Its shape, as raw material:

- The check of [F12] first, since two decisions rest on memory: a short scene written as H.264 and as HEVC with alpha and read back.
- The engine next, since the app can only show what it answers: the movie formats and `--codec` [B15], [B16]; a picture read from its prop's folder [B06]; a prop drawn alone with its own layout and schedule [B13]; an entry's text as written from `SceneFile` [B11]; the walk over a folder and `liven export` [B17], [B18]; `--library` [B02]. Each with its tests, and `./check-frames` after them.
- Then the logic that needs no window, in `LivenAppCore` with tests: the library's folders and what each section lists; what copying a prop carries and when it asks [B04] to [B06]; what a drop writes [B07], [B08]; a template's copy in each direction [B09]; the text of a prop saved from a selection and the edit beside it, with the equal-frames test [B10], [B11]; Embed Style [B04]; the Params pane's edits and a `$` value's binding [B14]; the batch's file list, names and report [B17].
- Then the windows: the Library setting and its migration [B02]; the panel and its pictures [B03]; drag and drop onto the canvas [B07], [B08]; New from Template… and Save as Template… [B09]; Save Selection as Prop… [B10]; a prop's window [B12] to [B14]; the Format pop-up and Export Folder… with its sheet and report [B15], [B17].
- `docs/liven.md` and `CLAUDE.md`'s layout with each, and the earlier brief's Status when the stage lands.

The export work depends on nothing in the library work and may be walked first or last. Within the library, the prop's window [B12] to [B14] is the largest piece and stands on [B13] alone, so it can follow everything else.

---

## The calls made here without asking {#calls}

Three decisions are the user's, asked and answered: the library is a folder they choose [B01], a prop is edited in a window of its own [B12], and the formats added are H.264 MP4 and HEVC with alpha [B15]. The rest were taken as recommended, each the user's to overrule:

1. The Library folder replaces the Styles Folder setting, styles being `<library>/styles`; an old setting works until a library is chosen, and `liven` gains `--library` [B02].
2. The library is a panel down the window's left side, hidden until shown, with pictures drawn by the engine and the scene's own props listed apart from the library's [B03].
3. A prop taken from the library is copied beside the scene; a style is named, and Embed Style makes a scene stand alone [B04].
4. A scene's copy of a prop and the library's original change only when asked, with Add to Library and Update from Library [B05].
5. A picture a prop names is read from the prop's folder and is copied with it [B06].
6. A template starts a new scene through New from Template… and is saved with Save as Template…; it is never dropped into an open scene [B09].
7. Save Selection as Prop takes loose shapes or one group, turns each beat named into a param the use hands in, puts the use where the last selected entry stood, and refuses nested groups, prop uses, `tuck` and an `id` used from outside [B11].
8. A prop's window draws it in the scene it was opened from, or alone with its defaults in the built-in look [B13].
9. A prop's window has a Params pane without rename, shows and binds `$` values, and offers nothing a prop's shape may not say; a file is a prop by how it was opened, a `props` folder, or `[params]` [B14].
10. H.264 is drawn on the style's ground colour, refuses an odd side, has one fixed quality, and both new formats are tested by reading frames back, not by bytes [B16].
11. Export Folder… takes the scenes directly in one folder, draws them strictly, goes on past a failure and reports at the end, keeps finished scenes on Cancel, writes a one-frame scene as a PNG, and replaces existing files after one confirmation [B17].
12. `liven export` does the same from the command line, through one walk in `LivenKit` [B18].

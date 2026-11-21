<!-- brief-skeleton v1 -->

# Styles and stills: choosing and editing a look, a document that is one frame, named moments, and PNG export

**Purpose:** Liven.app edits what is in a scene and when, but its look is a name shown in grey: a style cannot be chosen or changed in the app, a scene that never moves still wears a timeline, no moment of a scene can be kept by name, and a frame is exported at one size with whatever ground it has. Stage 6 makes the look and the still things the app handles.

---

## Purpose {#purpose}

This is stage 6 of the app's plan (`briefs/overture-app-brief.md`, Exit: "Document settings, the style editor and stills [B09], [B10]"), whose Status ends: "Next is stage 6 … on a brief of its own." Stages 1 to 5 and the prompt have landed. The two decisions it builds are that brief's:

> **[B09] Stills are first-class.** … A document with no acts is a still and shows no timeline; any moment of a motion scene can be marked as a named frame; either exports as PNG at 1×, 2× or a set size, with its background or with transparency.

> **[B10]** … **Style**: choose one and the scene redraws in it; edit palette, shadow, motion timings and type face; save the result as a new style.

The user, opening this brief on 2026-11-20, named five things: choosing a style and seeing the scene redraw in it; editing palette, shadow, motion timings and type face and saving the result as a new style file; a document with no acts as a still with no timeline; marking any moment of a scene as a named frame; and PNG export at 1×, 2× or a set size, with the background or with transparency. Two limits came with them: "Whatever document settings the inspector already covers are not repeated", and "AppKit only, no sound". The user also asked that no question be put to them: each open choice below is taken as recommended and marked **(my call)**, and those calls are listed again at the end.

---

## Evidence {#evidence}

**[F01] The inspector's Document pane already covers size, rate and end, and shows the style as a label.** `Sources/LivenApp/DocumentPane.swift` builds Canvas (the size table, Width, Height), Frame Rate, End with the length under it, and a `Style` row that is a `LiveLabel` of `DocumentFields.style` ("tug · built-in", "paper · paper.toml"). Nothing in the app writes any key under `[style]`. **(verified)**

**[F02] A style is five tables, and a scene overrides any key of one.** `Sources/LivenKit/Style.swift`: `ground` (color, line, pattern, pitch, line_alpha, line_width, to), `palette` (role to hex), `shadow` (dy, blur, alpha), `motion` (flight, tuck, clear, move, spin) and `type` (font). `Style.load` merges the named file over the built-in values and the scene's `[style]` table over both, so a scene's override wins whatever style is named. `Examples/chirp.toml` and two of the posted Shorts carry such overrides. **(verified)**

**[F03] A palette override can add or recolour a role and cannot remove one.** The merge is `deepMerge`, key over key, and `Style.init` adds each `[palette]` key to the built-in fourteen. **(verified)**

**[F04] Styles come from one folder, and a path in a scene is read from the working directory.** The app looks a name up in `Settings.stylesFolder`, chosen in File ▸ Choose Styles Folder… and in Settings; with none, only the built-in `tug` resolves and any other name is refused. `Style.load` treats a name ending `.toml` as `URL(fileURLWithPath: name)`, which for a relative path means the process's working directory, not the scene's folder. No file of the fixture corpus or of `Examples/` names a style by path. **(verified by reading and grep; the app's working directory was not printed)**

**[F05] A style's font is one PostScript name, and a missing one falls back silently.** `Style.type(_:)` is `NSFont(name: font, size:) ?? NSFont.boldSystemFont(ofSize:)`. `text` and `pill` draw with it. **(verified)**

**[F06] The app already redraws on any edit and on any change to the style file.** An `Edit` goes through `SceneFile`, is saved, and the scene is drawn again (`Editing`, `SceneLoad.draw`); `Env.sources` holds the resolved style file, which the window watches. `SceneFile.set` starts a table a key is set in, so `style.shadow.blur` can be written into a scene with no `[style]`. `SceneFile` reads a style file as well as a scene. **(verified; the starting of a nested table such as `[style.shadow]` in a scene with no `[style]` is read from the timeline stage's notes, not re-run)**

**[F07] A scene with shapes and no acts must say `end`, and then draws the same frame many times.** `Scene.init` throws "… never leaves …, so the scene has no end: give `end`" for any shape with no tuck, exit, `gone` move or `stay = false` blink, unless `end` is written. Insert therefore writes `end` (the present length, or 4 seconds) with the first shape. A scene with no shapes at all is one frame. So a still made in the app today is `end = 4`: 121 identical frames at 30 fps. **(verified, `Sources/LivenKit/Scene.swift` and `docs/liven.md`, "Insert")**

**[F08] Nothing tells the app a scene is still.** `SceneSchedule` lists the acts of what the scene file writes; a shape inside a prop file has no item there, so an empty schedule does not prove nothing moves. The top-level `clear` and a `snap` beat also move the ground. **(verified)**

**[F09] The timeline is always there.** `DocumentWindowController` lays `timelineView` under the canvas with a least height of `TimelineHeights.folded`; View ▸ Hide Timeline folds it to its strip and ruler and never removes it. The play button, the time and the loop toggle live in that strip. **(verified)**

**[F10] A scene refuses a top-level key it does not know.** `Scene.init` allows `size, fps, style, beats, template, group, shape, cells, clear, end, choreography`; `Pile` has its own list. A table of named moments needs the engine to accept it. `frames` already means the count of frames, in `Drawing.frames` and in the report line `liven render` prints. **(verified)**

**[F11] A frame is drawn at the scene's size only, and one frame's export has no options.** `Scene.image(at:panels:)` makes a canvas of `env.width` by `env.height`; `Pile` draws through its own bitmap. File ▸ Export Frame… (⌥⌘E) opens a save panel and calls `writeFrame(at:to:)`; `liven still` takes `--out`, `--at` and `--panel`. Transparency exists only as `pattern = "none"` in the style. **(verified)**

**[F12] Shadows will not follow a scaled context by themselves.** Core Graphics takes a shadow's offset and blur in base space, outside the transform. The engine sets a shadow in four places: `Scene.paint` twice (the drop shadow already takes a `shadowScale`, used by posters; the tuck's glow is a fixed 18), `Shapes/Crop.swift` and `Shapes/Basic.swift` (fixed numbers). Drawing at 2× by scaling the context would halve every shadow that does not multiply. **(the four call sites: verified; the base-space rule: from Core Graphics' documentation as I remember it, not tested here)**

**[F13] The ruler already carries named markers.** Beats and the end are markers in the ruler's band; they drag, are added at the playhead, renamed with `SceneFile.rename`, and deleted, each one edit (`TimelineBeats`, `TimelineParts`, `TimelinePicking`). A beat's time moves every act timed to it. **(verified)**

**[F14] The inspector has no tabs.** `InspectorView` shows one stack chosen by the selection (`Showing`); with nothing selected it is the Document pane alone. **(verified)**

---

## Decisions {#decisions}

### The style

**[B01] The Document pane's Style row becomes a pop-up that chooses the style.** It lists every `<name>.toml` of the styles folder by name, and `tug · built-in` where the folder has no `tug.toml` or there is no folder. Choosing one writes `style.name` in the scene, one edit, and the scene redraws in it by the path every edit takes [F06]. A last item, "Choose Styles Folder…", is the existing command. The rest of the pane is untouched [F01].

**[B02] Editing a look writes the scene's own `[style]` overrides, never the style file.** **(my call)** Each control writes one key, `style.palette.blue`, `style.shadow.blur`, `style.motion.flight`, `style.type.font`, as one edit through `SceneFile`. That is the mechanism the engine already has [F02], it gives live redraw and undo for nothing [F06], and it cannot change another scene: the posted Shorts' style files are edited by no control in the app. Editing a shared style in place was the alternative and is a non-goal.

**[B03] The editor is a second tab of the inspector, shown while nothing is selected.** **(my call)** The inspector gains two tabs at its head, Document and Style, as Keynote's document inspector has; with a selection it shows what it shows today [F14]. The Style tab holds, in order: the style's name; Ground; Palette; Shadow; Motion; Type; and two buttons, Revert to Style and Save as New Style…. A value the scene overrides is marked, and a section's Reset removes that table's overrides. For a scene the app cannot write (a `.json` scene, a pile, a file that does not read) the controls are greyed under the line the Document pane already shows.

**[B04] What each section holds.** Palette: a row per role with a colour well and its hex, the `-dark` tone beside its role, and Add Role; a role is removed only where the scene's override added it, since an override cannot take one away [F03]. Shadow: `dy`, `blur`, `alpha`. Motion: `flight`, `tuck`, `clear`, `move` in seconds and `spin`. Type: a family pop-up and a typeface pop-up, as Keynote has, writing the face's PostScript name; a font the Mac does not have is shown by name with a warning, since the engine draws it in the bold system font without saying so [F05].

**[B05] The ground is edited in the same tab.** **(my call)** The user's list for the editor names palette, shadow, motion and type; the ground is the fifth table of the same type [F02] and is what "background" means in the earlier brief's [B10] and in "with the background" below. Its controls are the keys the engine has: colour, a second colour for a gradient, pattern (grid, dots, plain, none), pitch, and the line's colour, alpha and width. A picture as the ground is not built: a `picture` shape at the back of the scene already is one.

**[B06] Save as New Style… writes the resolved look as a new file and points the scene at it.** A save panel opens in the styles folder. The file is written fresh with every key of all five tables, under a one-line comment saying what it was saved from, so it stands alone whatever the built-in values later become. **(my call)** Then, as one edit, the scene's `style.name` is set to the new style and its overrides are removed. The test of it: the scene draws byte for byte the same frames before and after. Replacing an existing file is allowed only through the panel's own confirmation.

**[B07] A style saved outside the styles folder is named by path, read from the scene's folder.** **(my call)** A file saved in the styles folder is written as its bare name; one saved anywhere else as a path ending `.toml`, relative to the scene where it can be. The engine changes to read a relative `[style] name` path from the scene's folder instead of the working directory [F04]; `--style <path>` on the command line stays relative to where the command is run. With no styles folder set, the panel opens beside the scene. Where the shared library lives stays stage 7's question.

### The still

**[B08] A still is a scene in which nothing has an act, and the engine says so.** **(my call)** `Scene` gains a read-only answer, true when no shape or group it draws, a prop's included, has a fly, appear, move, tuck, exit, blink or type, and the ground does not clear [F08]. A pile is never a still. `end` does not enter into it: a scene with no acts and `end = 4` is a still that holds for four seconds as a movie. A shape that moves while it stands with no act written, a `wave`, a `crop` or a `mark` in a live state, counts as an act here: a scene holding one plays, so it is not a still, keeps its timeline, and needs `end` as before. Insert writes `end` with such a shape. (Added when the code was read against this brief, which had not pictured a shape that moves by itself.)

**[B09] A still needs no `end`.** **(my call)** The engine stops refusing a scene whose shapes never leave when the scene is a still: it is one frame, as a scene with no shapes already is [F07]. Insert no longer writes `end` into a still. The edit that gives a still its first act (Add Act) writes `end` in the same edit where the file has none, the present rule of Insert moved to where it is needed. A scene that threw before draws now, so no posted frame can change; `./check-frames` confirms it.

**[B10] A still's window has no timeline.** The timeline view, strip and ruler included, is removed from the window while the scene is a still, and the canvas takes its room [F09]; View ▸ Hide Timeline is disabled and playing does nothing. The prompt stays. The timeline returns in the same redraw that follows the edit giving the scene an act, whether that edit came from the inspector, the prompt or another program. Add Act stays in the inspector, so a still can always be made to move.

### Named frames

**[B11] A named frame is an entry of a `[stills]` table in the scene: a name and a time.** **(my call)** The time is written as any time is, seconds, a beat, or a beat and an offset, so a still marked on a beat follows it. The table is `[stills]` and not `[frames]` because `frames` is already the count of frames [F10]. It lives in the scene file because a scene is the document (the earlier brief's [B06] and [B11]) and a model or a person can write it. The engine accepts the table, checks each time as it checks any other, and gives the stills in `SceneSchedule` beside the beats; a still changes no frame. Names are letters, digits and `_`, as beats' are. Scenes only: a pile takes no `[stills]`.

**[B12] A still is a marker on the ruler, made and changed as a beat is.** Timeline ▸ "Add Still at Playhead" writes `still` (then `still2` …) at the playhead's time and opens its name for typing. Its marker sits in the ruler's band, drawn apart from a beat's; a click puts the playhead on it, a drag writes its time in the terms it is written in, a double-click on its name renames it, and Delete removes it [F13]. Each is one edit. The Document tab lists the scene's stills by name and time, where a click goes to one; that list is the one addition to the pane [F01].

### Export

**[B13] One engine call draws any moment at any scale, with or without the ground.** `LivenKit` gains a still's image at a time, a scale and a ground flag, for scenes and for the pile. Shapes are drawn as vectors at the scale, not enlarged from the 1× picture, and every shadow is multiplied by the scale so a 2× still is the 1× still with twice the pixels [F12]. At scale 1 with the ground it is the frame `writeFrame` writes today, byte for byte, and a test holds it to that.

**[B14] "With the background" is the frame as the scene draws it; "transparent" leaves the ground out.** **(my call)** With the background, a ground that is clearing at that moment is exported as it stands, partly clear, because that is the frame. Transparent draws no ground at all. Where the style's pattern is `none` there is no ground to include and the choice is greyed.

**[B15] A set size keeps the frame's shape.** **(my call)** The size choices are 1×, 2× and Custom; Custom takes a width or a height in pixels and the other follows, up to 16,384 a side (`CanvasSizes.largest`). A size of another shape would need a rule for cropping or padding, which nobody has asked for; Format ▸ Canvas Size changes the shape.

**[B16] Export Frame… gains the options, and Export Stills… writes every named one.** File ▸ Export Frame… (⌥⌘E) keeps its name and key, and its save panel gains Size and Background, remembered between exports. On a named still's time it offers `<scene> <name>.png`. File ▸ Export Stills… asks for a folder and writes each of `[stills]` as `<scene> <name>.png` with the same options, under the existing sheet with Cancel. For a one-frame document Export Movie… and Export Frames… are disabled.

**[B17] The command can write what the app writes.** `liven still` gains `--still <name>` (a time by name), `--scale <n>` or `--width <px>` or `--height <px>`, and `--no-ground`. The app's export and the command's are the same engine call, and a test compares them, as stage 4 held the app's exports to `liven`'s. `vid scene` in `vids` is not changed here.

### Across all of it

**[B18] Every change is one edit by the existing path.** A style control, a chosen style, a still's marker and Save as New Style's change to the scene each go through `Editing` and `SceneFile`: one value changed, every comment in place, saved at once, one undo step back to the file's bytes. The new style file is a file the app creates; undoing the edit restores the scene and leaves the new file where it is.

**[B19] The posted Shorts' frames do not move.** The engine changes here are additive: a scale and a ground flag that default to today's drawing, a table that draws nothing, an answer about stillness, a refusal lifted from scenes that did not draw, and a style path no posted scene uses [F04]. `./check-frames` must print `1149 frames, 0 differ`.

**[B20] AppKit and Core Graphics only, no sound, and `docs/liven.md` says each thing as it lands.** "A style", "A scene" (`[stills]`, a still needing no `end`), "The app" and "Stills and posters" are the sections that change, and the app's bundle carries the reference for the prompt's AI, so a prompt can mark a still or change a colour by writing the file.

---

## Non-goals {#non-goals}

- **Document settings the inspector already has.** Canvas size, frame rate and `end` are not rebuilt or moved [F01].
- **Editing a style file in place.** Considered for the editor and rejected [B02]: one control would change every scene that names the style, the posted Shorts' among them. A style changes by saving a new one.
- **Removing or renaming a role of a named style from a scene.** An override cannot do it [F03]; it is done in a style file's text.
- **A picture, or any new pattern, as the ground.** The ground's controls are the engine's present keys [B05].
- **A set size of another shape, with cropping or padding** [B15].
- **Posters in the app.** `--panel` stays a command-line composition; a named frame is one moment.
- **Other export formats** (JPEG, PDF, H.264, GIF). Still the earlier brief's open question.
- **The library.** Props, scene templates, where shared styles are kept, embedding a style in a document and batch export of a folder of scenes are stage 7.
- **A separate file type or window kind for stills.** A still is a scene file, known by having no acts [B08].
- **Stills in a pile scene, and sound anywhere.**

---

## Exit {#exit}

**An arc**, in this repo alone. Its shape, as raw material:

- The engine first, since the app can only show what it answers: the still's image at a scale with or without the ground, with the shadows scaled [B13]; `[stills]` and its place in the schedule [B11]; stillness and the lifted `end` [B08], [B09]; the style path read from the scene's folder [B07]; `liven still`'s options [B17]. Each with its tests, and `./check-frames` after them.
- Then the logic that needs no window, in `LivenAppCore` with tests: the styles a folder offers and what choosing writes; each style field's edit and what marks an override; the text of a saved style and the edit that follows it; a still's marker edits; the export's size arithmetic and file names.
- Then the windows: the Style pop-up and the inspector's two tabs [B01], [B03]; the still's window without its timeline [B10]; the markers and the Document tab's list [B12]; the export panel's options and Export Stills… [B16].
- `docs/liven.md` and `CLAUDE.md`'s layout with each, and the earlier brief's Status when the stage lands.

The style work and the still work do not depend on each other after the engine step, so either may be walked first.

---

## The calls made here without asking {#calls}

The user asked for no questions. These are the choices taken as recommended, each the user's to overrule:

1. Edits to a look are written as the scene's `[style]` overrides, and no control changes a style file in place [B02].
2. The editor is a Style tab beside Document in the inspector, shown with nothing selected [B03].
3. The ground is edited there too, with the engine's present keys and no picture ground [B05].
4. A saved style is written fresh with every key, not as a copy of the file it came from, and the scene's overrides are removed in the same edit [B06].
5. A style saved outside the styles folder is named by a path the engine reads from the scene's folder [B07].
6. A still is "nothing has an act", answered by the engine, whatever `end` says [B08].
7. A still needs no `end`; Insert stops writing one into a still and the first Add Act writes it [B09].
8. Named frames are a `[stills]` table of the scene file, with times written as any time is [B11].
9. "With the background" exports a clearing ground as it stands at that moment [B14].
10. A set size keeps the frame's shape: one side is typed and the other follows [B15].

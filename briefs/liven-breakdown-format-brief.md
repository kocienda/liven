<!-- tug-brief: fa0bbc78 -->
# Breakdown format: one scene file holds a whole script as shots between markers

**Purpose:** A script that runs several minutes needs many pictures: full-frame scenes for a voice-over, or a mix of talking to camera, full-frame scenes, split screens and overlays. Liven has no way to say, in a scene file, where one of those ends and the next begins, what kind each is, or how long each runs. This brief gives the file format that, so a breakdown can be written by hand and played.

This is the first of three briefs. `briefs/liven-breakdown-app-brief.md` is the app's side and `briefs/liven-breakdown-export-brief.md` what reaches Final Cut; both build on this one.

---

## Purpose {#purpose}

The user asked for a third tool beside Make Cast for Script… and Make Treatment from Reference…: "Let's say I have a script that's text-only (or mostly so). Let's say I want to *break it down* into the Liven scenes I would need for a pure voice-over from end-to-end, or the shots I would need if I planned to do a video where I talked straight to camera, had some full-screen inserts of Liven scenes and other split-screen inserts where it's half me talking into the camera with the other split a Liven scene."

A first sketch kept the breakdown as comments in the script and made one scene file a shot. The user then reached for how Macromedia Director did it: "I used markers in director to provide breakdowns in the score where a certain section of the CD would start at a certain frame number... I think we might need to add some bingo features that would enable me to do a script breakdown and create all of the necessary scenes for the script in Liven as one liven file... using markers to sequester off the different sections." And: "we might be able to just create a section in the liven file format that includes a breakdown."

So the whole video is one scene file. Each shot is a section of it between two markers, on its own time, and the breakdown is a part of the file's format.

---

## Evidence {#evidence}

**[F01] A marker can already land on a spoken word.** A `[beats]` entry may be `{ cue = "…", on = "…", edge = "start" | "end", nth = n }` in place of a number (`docs/liven.md`, "Narration: markers on the words"; `Cues` in `Sources/LivenKit/Narration.swift`). It becomes a number before anything else reads the markers, a new take moves it with nothing in the scene edited, and `liven check` refuses a quote the narration does not say, says more than once with no `nth`, or cannot find, naming the nearest lines. **(verified, read from the reference)**

**[F02] A group already runs on its own time from a marker.** A group or a sprite may carry `clock`, whose `start` is "the time, in seconds or a marker with an offset (`"intro+0.5"`), at which the clock's time is 0" (`docs/liven.md`, "Clocks: a group's own time"; `Sources/LivenKit/Clock.swift`). Every act's times and every `frame` formula's `t` inside run on it. **(verified)**

**[F03] Nothing holds a group to a stretch of time.** A `once` clock "runs from `start` on and keeps running past its span", and plays the run-up before `start`. A thing is on screen from its first act to its `exit`; no key says a group is drawn only between two times. **(verified, read from the reference; no such key was found)**

**[F04] The scene has one narration.** `[narration]` names one take, one script and one rate, and `<scene>.words.json` beside the scene holds every word's start and end, with `estimated` true when the times came from a rate and not from a take (`docs/liven.md`, "Narration"). **(verified)**

**[F05] A formula can read a marker, and an act's `at` can name one.** "A quoted marker is a number like any other once the scene is read: an act's `at = "files+0.2"`, a formula's `= scene + i * 0.1`". The scene's `end` may name a marker the same way. **(verified)**

**[F06] A style's ground has no opacity.** `Style.Ground` (`Sources/LivenKit/Style.swift:8`) holds `color`, `line`, `pattern`, `pitch`, `lineAlpha`, `lineWidth`, `to`, `second` and `secondLine`. `pattern = "none"` leaves the frames transparent wherever no shape is. A ground is the same for the whole scene. **(verified)**

**[F07] A movie with alpha is already transparent where nothing stands.** `MovieFormat` (`Sources/LivenKit/Output.swift`) writes ProRes 4444 and HEVC with alpha; only H.264 is drawn on the ground's color. **(verified)**

**[F08] A cast member's own names are already scoped to its use.** `Props.scoped(_:in:)` (`Sources/LivenKit/Prop.swift:238`) makes a member's `id` `<use>/<id>` in the scene, and the member's own shapes name each other bare. `Props.expand` writes a member into the scene's own groups, accents and moves, with nothing added at run time. **(verified)**

**[F09] `liven shots` is taken.** It writes a reference's reading into a folder (`Sources/liven/`, through `ReferenceReading`). **(verified, from `CLAUDE.md`)**

**[F10] The posted Shorts' frames are gated.** `./check-frames` draws the posted Shorts' scenes and must print `1149 frames, 0 differ`. None of those scenes has a `[shot]` or `[breakdown]` table. **(verified, from `CLAUDE.md`; the second sentence is true by the keys being new)**

---

## Decisions {#decisions}

**[B01] The whole video is one scene file, and a shot is a section of it.** There is one script, one take and one words file ([F04]), so no shot needs its own slice of the narration, and playing the file plays the video. The user chose this over one file a shot, and said plainly that the file's size is not a worry and that parting shots out into their own files can wait until a real video needs it.

**[B02] The breakdown is in the file, as a `[breakdown]` table and one `[shot.<name>]` table a shot.** The script stays prose with its cast comments. Shot comments in the script, the first sketch's idea, are dropped: two places that say where the cuts are would drift.

`[breakdown]` says what holds for the whole video:

| Key | Is |
|---|---|
| `shoot` | `"camera"` or `"voice-over"` |
| `side` | `"right"` (the default) or `"left"`: the half a split's scene takes |
| `scrim` | the color and opacity an overlay lays over the camera |
| `about` | a line of prose on how this video is to be broken down |

`[shot.<name>]` says one shot, and the shots run in the order the file writes them:

| Key | Is |
|---|---|
| `kind` | `"camera"`, `"scene"`, `"split"` or `"overlay"` |
| `note` | what the shot shows, in a sentence |
| `cue`, `on`, `edge`, `nth` | the words the shot starts on, as a marker quotes the narration ([F01]) |
| `length` | seconds, for a shot with no spoken words ([B07]) |
| `side` | a split's side, where it differs from the video's |
| `scrim` | an overlay's scrim, where it differs from the video's |

**[B03] The four kinds, and what Liven draws for each.**

| Kind | Means | Liven draws |
|---|---|---|
| `camera` | The speaker, to camera, full frame | nothing |
| `scene` | A full-frame Liven scene | the whole frame on the style's ground, opaque |
| `split` | Half the speaker, half a scene | the scene's half on the style's ground; the other half transparent |
| `overlay` | An alpha overlay over the speaker | the scrim over the whole frame, and the shot's content opaque on it |

Under `shoot = "voice-over"` every shot is a `scene`, and any other kind is refused when the file is read. The ground is therefore drawn shot by shot and no longer once for the scene ([F06]).

**[B04] A shot's start is a marker of its own name.** A shot with a `cue` starts where its words are spoken, by the rules a quoted marker already has ([F01]), refusals included. The first shot starts at 0 and needs no cue. The marker is known by the shot's name everywhere a marker is read ([F05]), so a name that is both a shot and a `[beats]` entry is refused. A cut is then moved by a new take with nothing edited, and a script that lost a cut's words is refused by `liven check` with the line, which is all the "out of step" the workflow needs.

**[B05] A shot is sequestered: nothing of it is drawn before its marker or from the next shot's marker on.** This is Director's "stop here". It is new ([F03]). The last shot ends where the narration's last word ends, or after its `length`, and the scene ends there unless it writes an `end`.

**[B06] A shot runs on its own time, which is 0 at its marker.** It is the clock a group already takes ([F02]), given by the shot and not written. A shot is then written as if it were its own small scene, and moving its marker moves all of it.

**[B07] A shot with no spoken words gives a `length`, and adds that much time to the video where it stands.** A title over a silent beat, or a voice-over that opens on a title with music, has no words to take a length from. The user agreed to this. Everything after such a shot is that much later than the words file says, and the sound is silent across it. Where the take already holds the pause, as the audio of a camera cut does, the shot is written with a `cue` and `edge = "end"` on the last word before the pause and no `length`, so the time is counted once.

**[B08] Names inside a shot are the shot's own.** Two shots will each want a `title`. A thing is named bare from inside its shot and `<shot>/<name>` from outside it, as a cast member's parts already are ([F08]). How a shot's things are written in the file is the open question below.

**[B09] A split's things are placed in the half's own space.** The half is a Stage of half the frame's width, its corner the half's corner, so changing `side` moves nothing the shot wrote. Left or right, right by default, is the user's call.

**[B10] The scrim is drawn by the scene.** An overlay's scrim is its color at its opacity over the whole frame, under the shot's content, so the exported overlay lies on the camera track finished and the look travels with the video. The user chose this over dimming the camera in Final Cut. The content over it is at its own opacity, fully opaque unless it says otherwise.

**[B11] Bingo and the acts can read a shot's length.** A shot's length is known only once the words are timed, so content has to be able to say "leave half a second before this shot ends" or "spread these five across the shot". Inside a shot, the shot's end is a marker in the shot's own time, which an act's `at` and a formula read as they read any marker ([F05]); from anywhere, a formula can ask a named shot's length. This is the Bingo feature the user asked for. The names are the plan's to choose; they must not collide with `length`, the outline reader, or `span`, the clock's key.

**[B12] The engine can draw a placeholder card for the camera, and can leave it out.** A `camera` shot draws a card with its number, name, first words and length; a `split` draws it on the camera's half; an `overlay` draws it under the scrim. The user asked for "a placeholder for every camera shot I will need to add in later in Final Cut". The cards are an option of the drawing, on where the video is being watched and off where a shot's movie is written, so nobody has to remember to remove them.

**[B13] The engine gives the shot list, and a command prints it.** One read-only schedule of the shots says, for each: its number, kind, name, note, start, end, length, first words, whether it holds anything, and whether its times are estimated ([F04]). The app's Breakdown tab and the export both read it, and neither works it out again. `liven breakdown <scene>` prints it, since `liven shots` is taken ([F09]), and `liven check` notes the shots in its summary.

**[B14] A file with no `[shot]` table is untouched.** Every scene that exists reads and draws as it does now, and `./check-frames` prints `1149 frames, 0 differ` ([F10]).

**[B15] The format is documented and has an example.** `docs/liven.md` gains a section on the breakdown, `CLAUDE.md` its entries, and `Examples/` a short breakdown with its script and estimated words, holding at least one shot of each kind and one with a `length`, which the tests read.

---

## Open Questions {#open-questions}

- **How a shot's things are written in the file.** Two shapes fit [B08]. Nested: a shot's shapes, groups and markers under its own table, expanded into the scene's groups as a cast member's use is ([F08]), which gives the scoping by where a thing is written. Flat: the file's own `[[shape]]` and `[group.<name>]` tables, each saying which shot it is in, as a thing says `in` a group. Nested reads better and reuses the cast's machinery, but every edit the app makes is by an address in the file (`SceneFile`, `SceneLayout`), and those are top-level `[[shape]]` places today. Settling it needs a reading of `SceneFile`'s addresses and of `Props.expand`, and it changes what the app's brief has to do.
- **What a sequestered shot does to its acts.** [B05] cuts a shot off at the next marker. Whether an `exit` still running there is simply cut, and whether a simulated thing or a `loop` clock inside a shot is allowed, follow from how the shot's clock is given ([B06]) and from `Clock`'s refusals. The answer should be read out of `Clock.swift` and `Simulation.swift` and written as rules, with a refusal for what cannot be allowed.
- **A `length` shot once the camera cut's audio arrives.** By [B07] a silent shot written with `length` before the shoot has to be rewritten with a `cue` once the take holds its pause, or its time is counted twice. Whether `liven check` should note a `length` shot beside a take that is not an estimate, so the author is told, is unsettled.
- **A tall frame's split.** `side` is left or right. A Short's frame is 1080 × 1920, where halves side by side are very narrow. Nothing here says what a split is on a tall frame; it may be that it is simply not used there.

---

## Non-goals {#non-goals}

- **A project document.** The user asked whether a project type was needed. It is not: the one file is the project, and a second file would say again what the first says.
- **A shot in its own file.** Everything is in one file for now, by the user's call. A scene can already `take` a group of another file, and that is where parting out would start, later.
- **Shot comments in the script.** Rejected by [B02]. The script's cast comments are unchanged.
- **Compositing the camera, or an edit list.** Liven stops at its own pictures. The user cuts in Final Cut.
- **A go-to in the file.** Director's go-to-a-marker was for buttons. A video has none; jumping between markers is the app's playhead.
- **A top and bottom split.** Only left and right were asked for.
- **The slate cards.** They belong to the animatic, in the export's brief.

---

## Exit {#exit}

**An arc**, `liven-breakdown-format`, in the engine and the command alone. Its first steps, in the order they must land:

1. Settle how a shot's things are written, from `SceneFile` and `Props.expand`, and write the answer into this brief.
2. Read `[breakdown]` and `[shot.<name>]`, with their refusals, and give each shot its marker ([B02], [B04]).
3. Give a shot its clock, sequester it, and scope its names ([B05], [B06], [B08]).
4. The inserted time of a `length` shot ([B07]).
5. The kinds: the ground shot by shot, the split's half, the scrim ([B03], [B09], [B10]).
6. The shot's end and length for acts and Bingo ([B11]).
7. The cards, as an option of the drawing ([B12]).
8. The shot schedule, `liven breakdown`, and `liven check`'s note ([B13]).
9. The example, the reference, `CLAUDE.md`, the tests, and the frame gate ([B14], [B15]).

When it lands, a breakdown can be written by hand, checked, played in the app as any scene is, and printed as a list.

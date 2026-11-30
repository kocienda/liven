<!-- tug-brief: 0b2dcf6b -->
# Breakdown export: a movie a shot, the shot list, and an animatic with slates

**Purpose:** A breakdown in one scene file plays as the whole video, but the user cuts in Final Cut and needs it in pieces: each shot Liven draws as its own movie, a list that says where every shot goes, and a guide of the whole video with a place marked for every camera shot still to be added.

This is the third of three briefs. It builds on `briefs/liven-breakdown-format-brief.md`, whose decisions it cites as "format [B..]", and follows `briefs/liven-breakdown-app-brief.md`.

---

## Purpose {#purpose}

On where Liven stops, the user said: "Separate. You picked the correct stopping point. I'll handle the editing in Final Cut." The stopping point was the scenes, their lengths and the shot list.

On playing the whole video with a stand-in for the camera: "Yes! Give me a placeholder for every camera shot I will need to add in later in Final Cut." On the guide movie: it "should probably include inserted cards to describe the different shots, so it's easy to see which shot is which. I can cut around this in Final Cut." And on those cards: "Use the clapperboard in the slate cards! The one-second card seems right."

---

## Evidence {#evidence}

**[F01] A movie is written of the whole drawing.** `writeMovie(_:to:format:progress:)` and `writeFrames` (`Sources/LivenKit/Output.swift:13`, `:140`) take a `Drawing` and write every frame of it. `liven render` has no flag for a stretch of time. **(verified; a search of `Sources/liven/main.swift` for a range flag found none)**

**[F02] A movie carries no sound.** `Output.swift` has no audio track: a search of it for "audio" finds nothing. The take is played by the app alone (`NarrationSound.swift`). **(verified)**

**[F03] Two of the three formats carry alpha.** `MovieFormat` is ProRes 4444 with alpha, the default "for Final Cut", H.264 with none, and HEVC with alpha. An H.264 movie is drawn on the ground's color wherever it would be transparent, and H.264 and HEVC need a frame with even sides. **(verified)**

**[F04] Movies are timed on an exact rational timebase.** `MovieTimebase` times a movie exactly at the fractional rates. **(verified, from `CLAUDE.md`)**

**[F05] The export has a File menu and a folder walk.** Export Movie…, Export Stills… and Export Folder… are in the File menu (`Sources/LivenApp/LivenApp.swift:320`); `BatchExport` holds Export Folder…'s choices, its one question, its report and the remembered movie format, over the engine's `FolderExport`, which the command's `liven export` calls too. **(verified)**

**[F06] The cast has a clapperboard in every manner.** `clapperboard.toml` is in `Sources/LivenKit/Styles/default/props/`, `tooled/props/` and `neomod/props/`. Default's is "a graphite slate ruled in paper... and its paper clapstick... lifted open on a red hinge pin", with a `stick` group about its hinge, and "closed, the stick lies down over the band". **(verified)**

**[F07] The engine gives the shots and the camera's cards.** By format [B13] one schedule says each shot's number, kind, name, note, start, end, length and first words, and whether its times are estimated; by format [B12] the cards are an option of the drawing. **(decisions of the format's brief, not yet code)**

**[F08] A reference's shots are already written to a folder with a JSON list.** `ReferenceFolder` writes each shot's strip and `shots.json` with the cut times and spans for `liven shots`. **(verified, from `CLAUDE.md`)**

---

## Decisions {#decisions}

**[B01] Liven stops at its own pictures.** It writes the shots it draws, the list and the animatic. It does not composite the camera and writes no edit list. This is the user's call.

**[B02] Export Shots… writes three things into a folder, each of which can be left out.** It is in the File menu beside the other exports ([F05]), and the command does the same, so a breakdown can be exported with no app open. The folder holds a movie for each shot Liven draws, the shot list, and the animatic.

**[B03] A shot's movie is the shot alone, at the whole frame.** One movie for each `scene`, `split` and `overlay` shot, and none for a `camera` shot. It has no card and no slate (format [B12]). Each is at the scene's full frame, so it drops onto the timeline in place:

| Kind | Its movie |
|---|---|
| `scene` | the whole frame on the style's ground, opaque |
| `split` | its half drawn, the camera's half transparent |
| `overlay` | the scrim and the content, with the scrim's opacity in the alpha |

The default format is ProRes 4444 with alpha ([F03]). H.264 is refused for a split or an overlay, saying why, since it would fill what must be transparent with the ground.

**[B04] The shots tile the video frame for frame.** Every frame of the video belongs to exactly one shot: the shot whose stretch holds the frame's time. A shot's movie is those frames, so laid end to end with the camera's shots they are the video with no frame dropped or doubled. Writing a stretch of a drawing is new ([F01]).

**[B05] A movie is named by its place in the whole list.** `<number>-<name>`, the number the shot's place among all the shots, camera shots counted, written with enough digits that the folder sorts in order. So the gaps in the numbers are the camera shots, and a movie's name matches its row in the list.

**[B06] The shot list is a readable file and a JSON file.** One row a shot, camera shots included: its number, kind, name, note, its in, out and length, the name of its movie, and the lines spoken in it. For a `camera` shot the lines are what is to be said to camera, so the list is also the shooting script. Times are written as timecode at the scene's rate and as seconds ([F04]), twice: on the video's own timeline, and on the animatic's, which the slates make longer ([B09]). Where the words are an estimate, the list says so at its head, and so does the export's report ([F07]). The JSON is for whatever reads it later, as a reference's `shots.json` is ([F08]).

**[B07] The animatic is the whole video as one H.264 movie, with the cards on.** It is the guide the user lays on a Final Cut track: a `camera` shot is its card, a `split` shows the card on the camera's half, and an `overlay` its scrim and content over the card (format [B12]). It is drawn on the ground's color where it would be transparent, as any H.264 movie is ([F03]).

**[B08] A one-second slate is inserted before every shot.** The user asked for inserted cards "so it's easy to see which shot is which", agreed to one second, and said they would cut around them. The slate shows the shot's number, kind, name and note. It is in the animatic alone, never in a shot's movie.

**[B09] The slate is drawn with the cast's clapperboard.** The user asked for it. It is the built-in member in the scene's manner ([F06]), on the style's ground, with the shot's words set on or beside the slate in the style's face. The slates add a second a shot to the animatic's length, which is why the list carries both timelines ([B06]).

**[B10] The animatic carries the take's sound.** It is silent under each slate and under a shot that adds time (format [B07]), and takes up where it left off. Where the scene has no take, the words being an estimate, the animatic is silent. A movie with sound is new ([F02]); it is made with AVFoundation, as everything here is.

**[B11] The export says what it wrote.** Its report counts the movies, names the list and the animatic, says how many shots are the camera's and so have no movie, and names any shot it left out and why, such as a shot that holds nothing.

**[B12] It is documented and tested.** `docs/liven.md` gains the export in "The app" and the command's part, `CLAUDE.md` its entries, and the example breakdown of the format's brief is what the tests export.

---

## Open Questions {#open-questions}

- **Whether the clapperboard claps.** The member's stick is a group about its hinge, open at rest and closed over the band ([F06]). A stick that comes down in the slate's second would mark each cut for the eye. Whether the three manners' members can be driven the same way is to be read from their rigs, held by `Tests/LivenKitTests/CastRigTests.swift`; if they cannot, the slate is still.
- **A drawn shot that holds nothing.** A `scene`, `split` or `overlay` shot still at the proposed stage has nothing to write. The lean is to leave its movie out and name it in the report ([B11]), and to show its note on a card in the animatic. Whether an empty shot should instead stop the export is unsettled.
- **Where a shot's movie begins when its marker falls between two frames.** [B04] gives each frame to one shot, so a shot's first frame may be a fraction of a frame after its marker. Whether the shot's own time is 0 at its marker or at its first frame decides whether a movie exported alone matches the same frames of the animatic exactly. It should be settled so that they match, and held by a test.

---

## Non-goals {#non-goals}

- **An edit list, FCPXML, or compositing the camera.** By [B01].
- **A half-size movie for a split.** Rejected by [B03]: at the full frame it lies in place, and only the camera's clip is moved.
- **Slates in the shots' movies, or cards in them.** By [B03] and [B08].
- **A slate of another length.** One second, settled.
- **Sound in a shot's movie.** The sound is the camera's or the voice-over's, and is cut in Final Cut; only the guide carries it.
- **Export Folder… over breakdowns.** A folder's walk writes each scene whole as it does now. A breakdown is exported with Export Shots….

---

## Exit {#exit}

**An arc**, `liven-breakdown-export`, opened once `liven-breakdown-format` and `liven-breakdown-app` have landed. Its first steps:

1. Write a stretch of a drawing as a movie, frame-exact, and settle where a shot's first frame falls ([B04]).
2. A shot's movie by kind, its name, and the refusal of H.264 where alpha is needed ([B03], [B05]).
3. The shot list, readable and JSON, on both timelines ([B06]).
4. The animatic: the cards on, the slates with the clapperboard, and the added time ([B07], [B08], [B09]).
5. The animatic's sound ([B10]).
6. Export Shots… in the app, the command, and the report ([B02], [B11]).
7. The reference, `CLAUDE.md` and the tests ([B12]).

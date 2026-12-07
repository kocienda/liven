<!-- tug-brief: a0374b73 -->
# A camera and sets

**Purpose:** A movie has no camera and no place. A zoom is a group's scale moved by hand, each shot arranges loose props on a flat ground, and a figure that walks toward the viewer has nothing to size it. This piece lets a movie state a camera and a set, and place every thing in one world.

It is the fourth piece of `briefs/liven-engine-in-depth-brief.md`, cited here as the direction, and follows `briefs/liven-painter-in-depth-brief.md`.

---

## Purpose {#purpose}

The user, 2026-12-06: "We need better cameras and lighting", and of the Last Supper: "There are individuals and objects on the table. The background has none of that complexity—it's created from basically simple planes." The secondary things and the background "are definitely *placed* in a 3D space even [if] they have no depth of their own."

This is sub-projects 1 and 2 of `notes/liven-method.md`, "Camera and depth" and "Sets".

---

## Evidence {#evidence}

**[F01] There is no camera and no place.** — `notes/liven-method.md`, "What was found": in `docs/liven.md` "camera" only ever means the speaker's footage, a zoom is a group's scale animated by hand, and a place's props are arranged from scratch in each shot. **(read from the notes; `docs/liven.md` was not searched again)**

**[F02] What the spikes had to fake.** — The direction's [F05]: a camera, detail by zoom, names and marks that hold their size, canted planes and things on them, a backdrop, a figure sized by depth, the camera written in the member with the set outside it, and the set's flats. **(read from the notes)**

**[F03] What a camera must give, from the depth mannequin.** — `notes/liven-method.md`, "The depth mannequin spike" and "How it joins back": a projection gives a place and a scale; depth for order and tone is taken before the camera's pitch; the root moves in the world and the figure grows as it comes toward the camera. **(read from the notes)**

**[F04] A scene's light is stated once, and a shot's lies over it.** — `SceneLight` reads `[light]` and `[shot.<name>.light]`, "fixed for the movie and read before any formula, a shot's keys over the movie's" (`CLAUDE.md`). Its direction, `floor`'s contact shadow, a path's `cast` and `distance`'s pull toward the sky are all worked in the frame today. **(read from `CLAUDE.md`)**

**[F05] `camera` is already a word in a movie.** — It is a shot's kind, the speaker filmed, which draws nothing, and `--cards` draws "the camera's cards". **(read from `CLAUDE.md`)**

**[F06] A box set is five planes.** — `notes/liven-method.md`, "The box set": a back wall facing the viewer, two side walls and a ceiling canted to one vanishing point, a floor, and what is drawn on a canted plane narrowing with it. **(read from the notes)**

**[F07] Every engine calls it a camera, and they agree on little else but a place, a target and a lens.** — glTF has `cameras`, each `perspective` or `orthographic`, with a vertical field of view. USD has a `Camera` with `focalLength` and an aperture, in millimeters. Blender's camera has `lens`, a focal length in millimeters, or an orthographic scale. Unity, Unreal, Godot, SceneKit and three.js each have a camera with a field of view in degrees; three.js and SceneKit aim one with a look-at. After Effects has a camera layer with a point of interest and presets named by focal length, 35 mm and 50 mm among them. The moves have film's names everywhere: pan, tilt, roll, dolly, truck, pedestal, zoom. **(from knowledge of those engines; nothing was fetched or checked against their current documents)**

---

## Decisions {#decisions}

**[B01] A camera is stated once, as the light is, in a table called `[camera]`.** The user, 2026-12-06: "Let's do a quick study and simply pick one." Every engine studied calls it a camera ([F07]), so Liven does. A movie's `[camera]`, and a shot's own `[shot.<name>.camera]` over it. A movie that states none is flat, by the direction's [B04]. A camera's values are moved in time by the means everything else is: acts, a `[[go]]`, a `frame` formula.

**[B01a] A camera's keys.** `at`, where it stands in the world. `look`, the point it looks at, which is how three.js, SceneKit and After Effects aim one and is what a person staging a shot knows. `lens`, a focal length in millimeters as on 35 mm film, measured across the frame's longer side, since that is the number a filmmaker already thinks in (24, 35, 50, 85) and Blender, USD and After Effects all take it. `roll`, in degrees. `kind`, `perspective` or `orthographic`, the two every engine has. Near and far limits are the engine's to work out and are never written.

**[B01b] A shot filmed by a real camera takes no `[camera]`.** A shot whose kind is `camera` or `footage` draws nothing, so a `[shot.<name>.camera]` on one is refused, as a `board` is. The odd reading of [F05] therefore never arises, and the shot kind keeps its name.

**[B02] Every thing has a place in the world.** A thing that says nothing stands on the picture plane where it is drawn today. A thing may say where it stands in depth, and which way its plane faces.

**[B03] A flat thing is a card or a billboard.** The direction's [B02]. A card is fixed in the world and narrows with its plane, and what is drawn on it narrows too: a poster, a hanging, a ruled ceiling. A billboard stands on the floor at a place and turns to face the camera about the upright axis, so a member of the flat cast can walk toward the viewer and grow without ever being seen edge on.

**[B04] A set is a cast member of planes, marks and views.** As sub-project 2 has it, built on the cast member's file and not a new format: its planes, each a card with its drawing; named marks where a sprite stands; and named views a camera goes to. A shot says which set and which view; a sprite stands on a mark.

**[B05] Size, order and distance come from the world.** A sprite on a floor is sized by how deep it stands. What is in front is the painter's to settle. A thing's pull toward the sky, which `distance` states by hand today, comes from how far it is from the camera where the set asks for it; a written `distance` still wins.

**[B06] A label and a mark may hold their size.** A thing can say it is placed in the world and drawn at one size on screen, which is the Faked lists' "names and marks that hold their size".

**[B07] The light is the world's.** `[light]`'s direction is a direction in the world; a contact shadow lies on the floor plane; a cast shade is the caster's outline carried along the light onto the plane that receives it. The rules of `docs/neomod.md`, "Light", are unchanged, and a flat movie's light reads as it does today.

**[B08] The Stage shows it and picks through it.** `SceneLayout` gives each thing's outline as the camera sees it, so selection and the canvas's outlines are right under a camera. Gestures that move a thing in depth are not in this piece.

**[B08a] What a gesture reads under a camera (settled while building the layout, 2026-12-06).** An outline's corners and whether it holds a point answer on the picture; everything an edit is written from, its center, box and pivot, stays on the thing's own plane, because an edit writes what it writes with no camera. A handle and a path's points are read on the thing's own plane. A drag that moves a thing is read on the plane its `at` is written in, the plane of what it is in at the thing's depth, through the point the pointer took the thing up at, so that point stays under the pointer: a wall turned by its own `plane` slides in the room, and a picture on a wall slides along the wall. Two limits follow from [B08]'s "gestures that move a thing in depth are not in this piece", and each is a follow-on: sizing by an edge handle a thing turned by its own `plane`, or a billboard, moves its center in the plane it is written in and not along its own; and a gesture read on a plane a camera sees does not snap, since the snap lines are the picture's.

**[B09] The checks.** A box set of five planes with a ruled ceiling, a billboard walking from the back wall to the front, and a camera push, added to `Examples/` in Neomod and to `Looks/looks.toml`; `./check-looks` with 0 differing among the existing looks; `docs/liven.md` gains the camera, the world and sets; the target movie's reading goes into `spikes/engine-in-depth/README.md`.

**[B09a] What a camera push cuts (settled while writing the examples, 2026-12-06).** The plan bounded the warm frames of a push that ask for a mesh by the scale steps the push crosses plus one. That holds for one thing; a room is fifty things, each at its own distance, and each crosses its own steps at its own frames, so in the example's push some thing crosses in most frames. What the bound was for is that a push never re-cuts what it has not brought to another step, and that is what is held: a kept thing a camera brings to another step is planned afresh in that picture (`FramePlan.cutsAnew`), so a warm frame cuts a mesh only where some thing crosses, never in every frame, and every frame is the one painted from nothing. Before this, the painter drew such a thing from its old mesh once and forgot it, which made a frame of a push differ by a few pixels with the order frames were painted in.

---

## Open Questions {#open-questions}

- **Whether the film's moves are named moves.** A pan, a dolly and a push could each be a move file a camera uses as a thing uses `enter`, found by `MotionCatalog`. It costs little and reads well; whether it is here or follows is settled when the box set's example is written.
- **How a place in depth is written.** A third number on `at`, or a key of its own. The first is the smaller change; whether three numbers on `at` break a reader that counts two is settled by reading `at`'s readers.
- **How Bingo reads the world.** `at` answers in the frame today. Whether a formula needs a thing's place in the world, and the camera's, as readers of their own is settled by writing the box set's example.
- **Whether a set's detail by zoom is the cast's forms by size.** A close view shows what a far one leaves out; `shed_below` and `[form.<name>]` choose by drawn height already, and under a camera the drawn height changes in time. Whether a form may change during a shot, or is chosen once a shot, wants a look at a push through a door.

---

## Non-goals {#non-goals}

- **Solid things.** Skeletons, forms and meshes are the next two pieces; here everything placed is flat.
- **Maps.** Sub-project 5 of the method.
- **Editing depth by gesture on the Stage.** [B08].
- **Depth of field, a lens's blur or distortion.** The direction's non-goals.

---

## Exit {#exit}

**An arc.** Its first steps, in order: the camera read as the light is, a flat movie unchanged; a thing's place in the world, cards and billboards; size, order and distance from the world; the light in the world, with `floor` and `cast`; a set as a cast member with marks and views; the layout under a camera; the example, the looks, the reference and the reading.

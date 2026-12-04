# The Liven method

A punch list for making Liven carry story. It sits between a sketch and a brief: it records what was found, what was decided and the sub-projects that follow, and each sub-project gets a brief of its own when it opens. Written 2026-12-04.

## The concern

Liven is good at small sketches: a laptop and a phone, as in `~/Desktop/livens/vhome-telnet-1.liven`. The worry is the involved scenes a voice-over needs:

- a Greek oracle with a Pythia;
- a succession of violin teachers;
- Ken playing the violin;
- a demo given to Steve Jobs;
- a real place, or a map that shows where Delphi is.

The sharpest form of the worry is about people. Having people carry actual story points will not come off while people are rendered unconvincingly and have only a few simple rigged movements.

## The Liven world

The goal is a graphical style developed completely, with these points:

- Liven is quirky.
- Liven does not aspire to realism.
- A Liven scene lives somewhere between 2D and 2.5D.
- Liven has characters that can carry action, narrative and story.
- Liven is a comic book world of its own.

## What was found

Read on 2026-12-04 from the Neomod cast, its face set, a person's rig, the reference and the three movies named below.

- **Faces are further along than bodies.** Neomod's `face-set.toml` has 11 mouths, 5 brows, 4 lids and about 40 named expressions. A person's rig (`Sources/LivenKit/Styles/neomod/props/lady.toml`) has two poses, `wave` and `hips`, and four gestures, `blink`, `nod`, `wave` and `walk`. People can feel, but they cannot do anything.
- **There is no camera.** In `docs/liven.md`, "camera" only ever means the speaker's footage. A zoom today is a group's scale animated by hand, and nothing has depth.
- **There is no notion of a place.** `~/Desktop/vid-knowing/knowing.liven` has `temple.toml`, `pythia.toml`, `map.toml` and `conference-table.toml` as loose props. Each shot arranges them from scratch on a flat ground.
- **Every person is a type.** All of them wear one face set at one angle, facing front. The only likeness work is `spikes/drawing-manner/carved/portraits.liven` (Lincoln, Napoleon, Shakespeare, in the Carved manner), whose rule is that a likeness is carried by a few known things: a hat, a beard, a collar.
- **Liven has spikes but no way of running them.** `spikes/` holds five folders of movies with a `notes.md` in some. Nothing says what a spike is, lists them, draws them together or says how one ends.

The conclusion: the cause of the worry is mostly staging, not rendering fidelity. Comics carry story with simple faces because they have staging, a camera, acting, speech bubbles and marks such as sweat drops and motion lines. Liven has none of those yet.

## Decisions

Settled with Ken on 2026-12-04.

1. **Grow Neomod, not a third manner.** The name `liven` is already the old dark look, and Neomod is the default with a full cast. "The Liven style" becomes a world chapter of `docs/neomod.md`.
2. **Neomod grows up.** Its "few large blocks, no line" was settled for objects and types at small sizes. It must grow to carry a likeness at head-and-shoulders size and a room that reads as a room. How it grows is the first spike's question, not a doubt about whether it can.
3. **Body angles are front, side and back.** Three-quarter is for an individual's head only, since every body angle multiplies the drawing across the whole cast.
4. **Characters speak in bubbles.** They are never lip-synced to the take. The narrator is the voice, and the characters are the comic.
5. **Map data is imported.** It is never fetched to build and never carried in the engine, except one world map in the built-in cast.
6. **An interior is a box of a few flat planes in simple perspective.** See the next section.
7. **Spikes come first.** A way to run spikes in Liven is built before any of the drawing or engine work, because every later sub-project begins with one.

## The box set

The reference is Leonardo's Last Supper (`spikes/target-frames/reference/last-supper.png`). Its room is wholly convincing and is made of very little:

- one flat back wall, facing the viewer, with three openings of light;
- two side walls, each a single canted plane narrowing toward one vanishing point;
- a ceiling, one more canted plane, ruled with a grid that narrows the same way;
- dark hangings along each side wall, the same shape repeated smaller, which is what measures the depth;
- one long table across the front as a flat band, and every figure in a single plane behind it.

That is five planes, one vanishing point and a row of figures at one depth. Liven needs less detail than this, not more. The first-person reference (`spikes/target-frames/reference/jobs-demo.png`, Ken demoing to Steve Jobs) is the same construction: a back wall with a poster and a display, a desk as a band, a floor, the subject at the middle depth and the back of a head cropped large at the front.

What this changes in the plan: depth is not only stacked planes that slide past one another. A set also has a vanishing point and canted planes, and what is drawn on a canted plane (a hanging, a poster, a coffered ceiling) must narrow with it. Core Graphics transforms cannot do that narrowing, so the engine would work it out on each outline's points. That is to be confirmed when the camera's brief is written.

## The sub-projects

Nine in all, numbered from -1 so the spike facility stands ahead of the eight it serves.

### -1. Spikes

A way to run a spike in Liven, as Tug has for its own surfaces. Tug's rule, carried over: a spike holds a question, it can always be seen, and it has two exits, neither of which is "leave it there".

- A spike is a folder under `spikes/` with a stated question, its movies, and the cast members and styles it needs beside them.
- One command or one window draws every movie of a spike together as sheets, so a spike is judged by looking.
- A spike's findings are written down in it as they are made.
- A spike ends by graduating (its drawings move into a style folder's cast, its rules into a manner document, its engine needs into a brief) or by being deleted.
- The open design question: a spike often wants something the engine does not yet do, such as a camera. The facility should say how a spike fakes it by hand and records what it had to fake.

### 0. Target frames

The first spike, with no engine work. Four stills drawn by hand in today's engine:

- Delphi from outside;
- the Pythia inside, with the flame, as a box set;
- the Jobs demo over Ken's shoulder;
- a map closing on Delphi.

It shows exactly what fails, settles how Neomod grows up and gives every later sub-project its acceptance test. Candidates for how Neomod grows, to be tried here: a third tone, a sparing line for features of a face, a close form with more detail for a member drawn large, and a grain or tone over large flat areas.

### 1. Camera and depth

The one engine addition that everything else waits on.

- A movie or a shot has a camera with a place, a zoom and a tilt, moved by acts as anything else is.
- A camera can go to a named view.
- A group has a depth, so near planes slide faster than far ones.
- A plane can be canted toward a vanishing point, and what is drawn on it narrows with it.
- A sprite standing on a floor is sized by how deep it stands.

### 2. Sets

A place as a cast member of a new kind, built on the cast member's existing slots and forms and not on a new file format.

- A set is its planes (for an interior, the box: back wall, side walls, ceiling, floor), its vanishing point, named marks where a sprite stands and named views such as `exterior`, `pediment` and `interior`.
- A shot says which set and which view. The Pythia stands on a mark, and the flame is a member in a slot.
- Outside to inside is a camera push through the door between two views.
- A close view shows detail a far one leaves out, such as the inscription on the pediment.

### 3. Individuals

A new kind of person-based cast member, the individual: a particular person and not a type.

- A head of its own in place of the shared face set's blank: hair, nose, ears, glasses and beard as parts.
- Three head angles: front, three-quarter and back. The back is what the first-person shot needs.
- Better facial treatments for emotion, and mouth shapes that carry speech beside a bubble.
- The likeness is carried by a few known things.
- The proving set: Lincoln, Napoleon and Shakespeare redrawn in Neomod from the Carved portraits, then Steve Jobs, Ken, the violin teacher and the Pythia.

### 4. Actions and speech

The moves that come together as how Liven people act.

- A vocabulary every person shares: sit, stand, point, hold, give, take, look at, turn, shrug, think, talk, listen, bow and kneel.
- A few specific ones: play violin, type and present.
- `talk` cycles a handful of mouth shapes while a bubble, tied to the speaker's mouth, types its line.
- Comics marks as cast members: a sweat drop, an exclamation, motion lines. They are cheap and carry a lot of emotion.

### 5. Maps

Maps of real places, contemporary and historical, in the manner of the maps in Raiders of the Lost Ark.

- `liven import` reads GeoJSON (Natural Earth is public domain) into a map cast member drawn in the manner.
- A function places a thing by latitude and longitude, so Delphi stands where it is.
- More detail appears as the camera closes, by the forms-by-size rule the cast already has.
- A journey is a route path with a `draw` and a thing riding it `along`, both of which the engine has today.
- A historical map is layers of labels and borders over the same coastline.

### 6. First-person shot

A scene seen through a person's eyes. It needs no engine work of its own.

- It is a view of a set with a near plane holding the back of a head and shoulders, cropped large, and the subject facing out at the middle depth.
- It needs the camera, a set and an individual's back view, and a seated pose from the actions.
- The Jobs demo reference is its acceptance test.

### 7. The manner

A world chapter for `docs/neomod.md`, which turns the five points of the Liven world into rules.

- How a place is staged in planes, and how a box set is built.
- How the camera behaves.
- How people act, speak and react.
- Bubbles, marks and lettering.
- It is written as the sub-projects before it settle each rule, not up front.

## How they stack

| Layer | Parts |
|---|---|
| Story shots | location shot, map shot, first-person shot, an exchange between people |
| Cast | sets, maps, individuals, actions |
| Engine | camera, depth and canted planes, map import, a bubble tied to a mouth |
| Across all three | the manner, and spikes as the way each is begun |

## Order

1. Spikes (-1).
2. Target frames (0).
3. Camera and depth (1) and individuals (3) side by side, since one is engine work and the other is drawing.
4. Sets (2) and actions and speech (4).
5. Maps (5).
6. First-person shot (6), as the capstone.
7. The manner (7) is written throughout and finished last.

`~/Desktop/vid-knowing/knowing.liven` is the proving ground throughout. Delphi exercises sets and maps, the violin story exercises individuals and actions, and the Jobs demo exercises the first-person shot.

## Open questions

- How Neomod grows up to carry a likeness and a room. Target frames answers it.
- Whether the engine narrows the drawing on a canted plane itself, or a set's canted planes are drawn already narrowed by hand. The camera's brief answers it.
- How a spike fakes an engine feature that does not exist yet. The spikes brief answers it.

## References

- `~/Desktop/livens/vhome-telnet-1.liven`: what Liven does well today.
- `~/Desktop/vid-knowing/knowing.liven`: the video whose scenes set the bar, with its `props/`.
- `spikes/drawing-manner/carved/portraits.liven`: the first likeness study.
- `spikes/target-frames/reference/jobs-demo.png`: the first-person reference.
- `spikes/target-frames/reference/last-supper.png`: the box set reference.

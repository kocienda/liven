# The Liven method

A punch list for making Liven carry story. It sits between a sketch and a brief: it records what was found, what was decided and the sub-projects that follow, and each sub-project gets a brief of its own when it opens. Written 2026-12-04.

## Where the work stands

Updated 2026-12-04, after the review of round 8 and with round 9 drawn, and on 2026-12-05 with the depth mannequin spike's round 2 reviewed ("The depth mannequin spike", below). This section is the place to pick the work up from.

### Done

- **Sub-project -1, spikes, has landed** (`2601598b`, from `briefs/liven-spikes-brief.md`). A spike is a folder `spikes/<name>/` with a `spike.toml`, a `notes.md`, its movies, `props/`, an ignored `reference/` and untracked rounds in `out/r<n>/`. `liven spike <name>` draws a round's sheets and its `index.png`, `--round` starts the next round, and `--list` lists every spike. The rules are in `spikes/README.md` and the procedure is the `/spike` skill in `.claude/skills/spike/`.
- **Sub-project 0, target frames, is open** as `spikes/target-frames/`, with rounds 1 and 2 drawn and reviewed. Round 1 is committed (`a690f1ee`). Round 2 is committed (`cc0e32d2`). Rounds 3 and 4, the individual alone and the map, are drawn, reviewed and committed (`468ed710`), with the `limb` shape kind added to the engine for round 4. Rounds 5 and 6 are drawn, reviewed and committed (`3be00b6e`), with `notes/liven-cartography.md`. The user has set the map aside as good enough for now; the work turns to the individual and its rig. Round 7, the individual alone, is drawn and reviewed ("across the board, this is really excellent progress, but we still have some work to do"): an engine change that keeps a `frame` formula that reads no time, the body's rig (hand, foot, trousers, weight) and the structure of a face.

### The spike's state

Everything is in `spikes/target-frames/notes.md`: the question, each round's direction, what each sheet showed, the user's answers, the build's needs, and the Faked list, which is the raw material for the engine briefs. Read it first.

- Its movies: `delphi.liven`, `pythia.liven`, `demo.liven`, `map.liven` and `individual.liven`.
- Its cast members, in `props/`: `individual.toml` (the build and the face rig, about 3,000 lines), `demo-jobs.toml`, `pythia-priestess.toml`, `pythia-tripod.toml`, and the map's `map-rose.toml`, `map-serpent.toml` and `map-whale.toml`.
- Its sheets: `out/r1/index.png` to `out/r6/index.png`. The individual's own sheet is `out/r6/individual.png`, with four stills: `sheet` (the bodies and poses), `hands_faces` (the hand words, the man's moods, six people from the menu), `faces` (one woman through the moods, parts by amount, a blend, turn and tilt) and `jobs`. The rounds' sheets are untracked: draw one again with `liven spike target-frames`, or a still with `liven still spikes/target-frames/individual.liven --still <name>`.
- `spike.toml` says round 9, which is drawn (`out/r9/`). The individual's stills are now twelve: `sheet`, `hands_faces`, `faces`, `jobs`, `body`, `structure`, `bone`, `features`, `random`, `caricature`, `lincoln` and `napoleon`. A round is drawn with `liven spike target-frames` after `swift build -c release --product liven`; the release build loads the sheet in about a third of the debug build's time. The map is drawn to `notes/liven-cartography.md`, whose rule keys its comments cite.
- Round 1's `demo.liven`, with the larger head of Jobs the user praised, is in git at `a690f1ee`: `git show a690f1ee:spikes/target-frames/demo.liven`.

### What the rounds settled

1. **Places carry.** A scene built of flat enamel planes, with depth told by tone, by repetition and by overlap, reads as a real place. Delphi and the map worked from round 1.
2. **The box set works.** Five flat planes to one vanishing point, with things repeated smaller down the walls, make a room.
3. **A scene has its own sky and light.** Far planes go toward the scene's sky, never toward the style's teal ground. Neomod is jaunty, never dusk and gloom.
4. **The subject must pop.** Round 2's bright scenes fought their figures. The background is substantially desaturated, as aerial perspective, and full color and contrast are kept for the subject. This is the rule round 3 is drawn to.
5. **The cast's person is "an emoji with a body".** Story needs a new figure, the individual: proportioned, posable, with real hands. It is five or six heads tall with a larger head, so the face and eyes carry, and it must read as one body and not a bag of parts.
6. **A likeness is a few known things on a head large enough to show them.** Round 1's Jobs was "a good capture". A sparing line on a face (a nose, the rims of glasses) is accepted.
7. **A map is Raiders of the Lost Ark meets Neomod.** One color of land, one of sea, a route, a few places that stand out, and the whale and the sea monster. Round 2's mountains, wave marks, small ships and towers were too busy.
8. **Scenes do not use the style's hard shadow,** and they do use strokes for small marks. Both are departures the manner chapter will have to state.
9. **The palette has no scene colors.** Each round wrote them as hex; they are to become roles, likely a base color with a pull toward the sky.
10. **An individual is built from the bones out** (round 4, on the user's direction): a skeleton whose measures are data, then flesh, then skin, clothes and hair. One file is every build. The engine's `limb` shape, the flesh on a bone, was added for it.
11. **An individual's face is its own kind,** with whites, an iris, a gaze and lids. The cast's face set cannot carry it.
12. **The engine is given a tool where the drawing needs one,** when it is small and general, with its tests and docs, in the same pass.
13. **The map is set aside as good enough** (the review of round 6): one land color on one sea, a rounded coast, a red route that is one smooth curve, its head hidden until it clears Sardis and turning into a dot centered on the line's end at Delphi, one Delphi marker that grows with the camera, names wholly in their own water or land, and nothing that fades or swaps. Details may be resolved later (ATHENS small in the wide view, the entry pop of names, the tight turn round Sounion, the Isthmus).
14. **A face is its eyes and its mouth, and it must be attractive.** Round 4's were "homely and ugly"; round 5 fixed it ("I think this particular problem has been solved"). The rules that did it are in the spike's notes, round 5: a full chin, large eyes set apart and low, a curved lid as a thin crescent, a small nose mark, one clean mouth curve, thin brows with air under them, no shade on the skin.
15. **Liven stays MIT, with no encumbrance** (the user, during round 6). Only open, public domain or MIT-compatible material is used, with proper references. `notes/liven-cartography.md` is our own text under the MIT license: each rule is ours, a long-standing convention in our words, supported by the National Park Service's map standards, or an idea cited to a paper and restated from our maps. Three separate readings checked it against the noncommercial and share-alike works that had been read, and the last found no shared wording or order. A license is checked before outside material is used, not after.
16. **A hand at rest is cupped** (round 6, from the user's photographs in `reference/hands/`): finger bones that each curl, the little finger most, the thumb apart with open ground under it, drawn from the view the figure shows (`relaxed` hanging, seen from its edge; `cupped` on a lap, seen from its back). Never a flat board.
17. **A face is a rig, and a known person is a `with`** (round 6, on the user's direction). Features are chosen by word from a menu (head, eyes, brows, nose, lips, ears, hairdo, glasses, beard, collar) and tuned by measures; each of the eyes, brows and mouth has a state and an amount, the moods are presets of them, and a movie can drive the amounts in time. One file gives many people of one family. Jobs is a `with` of the general individual and nothing special-cased: the figure reads as him at once, the head alone does not yet.
18. **The rig has outgrown what a cast member's file can say cheaply.** The individual's sheet runs at 2 frames a second, and `liven check` on it takes about 8 s, because the engine sweeps every `frame` formula at every frame when a movie loads, and the rig is built of formulas.
19. **The sweep is fixed in the engine** (round 7). A `frame` formula that reads no `t`, no other thing and no other moment is worked out once and kept until its `pose` or `place` changes, and a shape finds its group by a table. At 30 frames a second the sheet's load went from 41.9 s to 6.2 s with every still the same. What a rig costs now is the expansion of each use: one individual loads in 0.4 s, and the sheet of 232 uses in 27 s in the debug build.
20. **Everything is rigged** (the user, reviewing round 6: "This is not about making specific changes for specific individuals. We need a way to systematize this work."). Round 7 made each answer a measure or a word with a default: a hand as curls, a spread and a thumb, with the hand words as presets; a foot's length; a cut of trousers; one `weight` on a seat and the ground; a head built from a skull's landmarks, with flesh as one fullness and skin as a color, an age and freckles; a beard's density and cover.
21. **The hand's size is solved; the hand at rest is not** (the review of round 7). "Size of the hand is much better. That problem has been solved. However, the slack hand at rest still looks very, very stilted and unnatural. We've done several rounds to try to improve this, but we're really not there yet. Perhaps what's missing is some sense of musculature to go on top of the bones in between the bones and the skin. We're still just showing bones. The bones are rigid, and so the hand is rigid." So a hand needs flesh between bone and skin: the pad at the thumb's root and the one on the little finger's side, the web between thumb and first finger, pads on the fingers, a palm that is a soft mass and one outline with the fingers, not tubes on a block. Point 16 is superseded by this.
22. **The structure of a face is accepted for a first version.** "The structure that you've added here is really, really great. I think for a V one to try to experiment, this will be really quite sufficient."
23. **Jobs's head comes nearer, but "his forehead is way too tall."** His `with` has `head = 46` and `forehead = 3`; bring the forehead down. The pale hollows beside his mouth are mine to remove.
24. **The sit and its weight are done for now.** "What you've done with sitting is maybe good enough for now. Let's call that done for the moment and move on to other things."
25. **The order is agreed:** the three engine tools first (a pose or a `[[go]]` that sets a param; a member's `bingo` reading its `$params`, with more than 8 parameters on a `fn`; an expansion shared between like uses), then another drawing pass, then a brief and the scenes.
26. **New in the review of round 7: a randomizer and caricature.** "One more thing I would like to add is a facial randomizer, which can just generate a random face, and perhaps even a random body to go along with it. but also like some sort of sense of how to caricature a certain person with a certain personality and have that be mapped to facial features." Two pieces: a seed that draws a person's measures at random, inside each measure's range so every result is of the family and attractive, for the face and perhaps the body; and a way from a personality to features, as named traits or types that are presets of measures, and an amount that pushes a person's measures away from the average, which is what a caricature is.
27. **The app cannot work with the sheet.** The user: "Moving around the `spikes/target-frames/individual.liven` file is far, far, far too slow. I get the spinning beach ball basically everywhere." The command's load is 27 s for 232 uses; the app was never profiled. A prompt for a separate session was written for this (profile the app by gesture, share an expansion between like uses, keep the load off the main thread, reload less). Check `git log` and the tree for what that session changed before starting round 8.

28. **Round 8 is drawn and not yet reviewed.** Its findings and six questions are in the spike's notes, "Round 8". In short: the engine now lets a member's `bingo` block read its `$params` (a `fn` takes 32 parameters), merged with the performance session's shared expansion, and the sheet of 282 uses checks in 9.7 s; a pose or a `[[go]]` that sets a param was not built, since it needs a way to name a member's shapes by position and a move that carries a limb's `width` first; the hand is bones, flesh and one skin; Jobs's forehead is down; `seed` draws a whole person; `caricature` is an amount and `type` is one of eight personalities, all through one layer of effective measures in the member's block.

29. **The review of round 8, and round 9.** Jobs is accepted ("Steve Jobs is in good shape now. Let's go with this."). The randomizer, caricature as an amount and the eight types are accepted ("Yes!"), and a seed now also draws a head's shape and a height. Lincoln and Napoleon were added as `with`s to test the design: Lincoln holds, bare head included; Napoleon's bare head points at him without being unmistakable, and wants a nose's profile and a lid's weight as measures. The user's correction: a hat sits on the head, never above it, and France's coat is blue; a hat is now worn on a fit line worked out from the skull. The hand: "much improved", "pretty okay" at a figure's distance, but "if we zoom in on hands and look at, say, a fist, it doesn't look at all like a fist yet", and one more pass on hands comes before the brief. A prototype (`spikes/target-frames/reference/hand-prototype/`) showed why and how: the hand's skeleton is flat, and a hand built from joints in three dimensions with one view, segments drawn in depth order, two tones, lines where one segment lies over another and nails draws a fist that reads from its back and its front. It costs 25 ms a hand and leans on tricks until the engine has four small tools: a member's block parsed once and a `let` kept for a use; a draw order by a formula; a word `if` that works out one branch; a shape hidden by a formula. The proposal is those tools, then the hand rebuilt on them with shaped segments, webs and a real thumb, then the rig's hand replaced, with its detail shed by size. It waits for the user's go-ahead. All of it is in the spike's notes, "Round 9".

### Next

1. **The hand, on the user's go-ahead** (point 29): the four engine tools, the hand rebuilt on them, the rig's hand replaced.
2. **Then a brief,** with the pose that sets a param, a nose's profile and a lid's weight in it.
3. **The depth mannequin spike's round 3** ("The depth mannequin spike", above): the individual on the skeleton in depth, then its graduation into a cast. It may change how the hand pass is done, since the hand prototype was already a hand in depth.
4. Then the scenes again, with the approved individual and desaturated backgrounds: `demo.liven` with Jobs on the new build, `pythia.liven`, `delphi.liven`. The user expects a brief before the work goes back into the scenes.
5. When the spike is answered, it graduates: its rules into a world chapter of `docs/neomod.md`, `notes/liven-cartography.md` with them, its drawings into the cast, and its Faked list and "What fought" lists into the briefs for sub-projects 1 to 5.

### The depth mannequin spike

`spikes/depth-mannequin/` asks whether a figure built on a skeleton in depth, seen through one camera, with flat Neomod flesh, reads as it walks in, turns toward the viewer and turns away on a flat set, and what a frame of it costs. Everything is in its `notes.md`: each round, the user's review of round 2, and the Faked list. Read it first.

- **Round 1** (committed `e707e91f`) was a bare mannequin that faked eight things the engine lacked. Its Faked list became five arcs that have all landed: `liven-draw-order-in-time` (`frame.z`), `liven-frame-once` (a `let` kept once a frame), `liven-outlines-by-formula` (points in depth, a limb by its ends, a path `through` points by formula), `liven-params-in-time` (`[[go]]` with `params`) and `liven-scene-light` (`[light]`, a limb's `lit`, `floor`, `shade`).
- **Round 2** (committed `7193039f`) rebuilt the mannequin on those arcs with no engine fakes. The answer was yes on both counts: it reads as one solid body at every yaw, walking from the side, from three quarters and toward the camera, on a flat set; and it costs 0.9 ms a frame to read and about 0.6 ms to draw (round 1: 10 ms and 10.8 ms). What carries it, and what round 3 keeps: the skeleton as `let`s that read the moving params, so it is posed once a frame; a camera with perspective written in the member (eye height, pitch, distance), so the root moves in the world and the figure grows as it comes toward the camera; depth for order and tone taken before the camera's pitch; flesh as `limb`s with `lit`; draw order by `frame.z` from depth; the third tone for a far limb; `floor` for the contact shadow; and what the figure does in time as params eased by `[[go]]`s, with `dist` moved beside the root so a planted foot holds still to the hundredth of a pixel.
- **The user's review of round 2 (2026-12-05):**
  1. *Stop refining the mannequin.* "Why are we still using this very lo-fi mannequin? When do we start seeing what a real individual would look like? I don't want to refine the mannequin very much, given that we have much nicer designs on tap." Round 3 puts the target-frames individual on the depth skeleton.
  2. *Every part with a front and a back shows which it is.* "Back should have a mark of its own. What else should?" The head (face against the back of the hair, ears from behind, glasses' temples), the garment (placket or neckline against a plain back with a yoke or collar band), trousers (fly against back pockets), shoes (toe against heel), hands (palm against knuckles and nails), knees against the backs of the knees.
  3. *The most natural turn,* more natural than marching on the spot or one planted pivot: a person turns from the top down, the head leading, then the shoulders, then the hips, and the feet step round last in two or three steps, the planted foot pivoting on its ball and held still in the world; a turn out of a walk curves the path rather than stopping first.
  4. *One more round, then it graduates into a cast.*
- **Round 3's direction:** the target-frames individual (`spikes/target-frames/props/individual.toml`, about 4,400 lines, drawn flat with a head `turn` that only slides the features) rebuilt on the depth mannequin's skeleton and camera. One known, approved person is the first subject: Jobs, whose `with` is `[template.jobs]` in `spikes/target-frames/individual.liven` (turtleneck, jeans, sneakers, glasses). The individual's proportions (five or six heads, a larger head), measures and look come across; its head becomes a skull in depth whose features stand on it and show by facing, so the face turns all the way round, and the hair, ears and glasses read from the back. The garment, trousers and shoes are worn over the limbs in depth. Each part with a front and a back shows it (point 2), and turns are the natural turn (point 3): separate yaws for head, chest and hips that lag one another, and footsteps placed in the world. The three movies stay: the turnaround, the walk sheet and the scene, with the scene's turns redone. The cost is measured again as in round 2. The mannequin's blocks are not refined further; its `props/mannequin.toml` stays as the reference for the skeleton and camera.
- **Round 3 is drawn and reviewed (2026-12-05): the motion is right and the character is lost.** The user: "The head and nose for these figures is *terrible*. Hands are awful too... we were way better with these earlier renderings... and by *a lot*." The round drew a new crude figure in Jobs's measures instead of carrying the flat individual's drawing, so the next round must use the flat individual's own head and hands, posed by the depth skeleton; it does not graduate yet. What was drawn: `props/individual.toml` is the individual in depth, cast as Jobs: his measures and colors, the trunk as two limbs whose width follows the heading, a skull in depth whose face is a patch inside the hairline and whose features show by facing, and a front and back mark on the head, top, jeans, knees, shoes and hands. The natural turn is a route: the sprite writes up to eight stretches on the floor, a movie eases one param `u` along it, and the member works out the root, the hips', chest's and head's headings (each looking farther ahead, so the head leads) and footsteps set down on the route that hold the floor (a traced heel moves 0.3 px while planted, against round 2's 15). It reads as him at every yaw and costs 2.9 ms of wall and 29 ms of CPU a frame to read and about 1 ms to draw. Weak: the head in profile, the hands (paddles; the hand rig did not come across), and the face's one fixed expression. Found on the way: a `let` that reads a list is never kept, which made the route as a list param a hundred times slower, so it is eight point params. The five questions for the user are in the spike's notes.
- **A tension with decision 3** ("Body angles are front, side and back. Three-quarter is for an individual's head only, since every body angle multiplies the drawing across the whole cast"): a skeleton in depth draws every angle from one rig, so the cost that decision guarded against goes away. It is for the user to confirm when round 3 is reviewed.
- **After round 3, it graduates:** the individual in depth into a cast, and the camera, a solid with faces, a disc's `lit` and anything else on its Faked list into a brief.

### How the rounds have been drawn

Each movie is drawn by its own background agent, to a direction written into the spike's notes before the agents start, so the frames read as one look. Each agent draws, looks at its own stills and fixes, then reports what worked, what it faked and what fought it. The reports are folded into the notes, `liven spike` draws the round, and the index sheet is looked at before the user is asked anything. A frame that depends on another's files (the Pythia on the individual's build) is drawn after it. Agents are told to touch only their own movie and `props/<prefix>-*.toml`, to edit with the edit tools and never the shell, and not to build or to run `liven spike`.
 A full pass on the individual takes an agent about 25 minutes; a map change about 5. An agent that drew a file can be sent a follow-up while the session lasts; after a compact a fresh agent is briefed from the notes. Each brief quotes the user's words, says what I read as the causes, and asks for an honest list of what is still weak. Pictures an agent makes while working go under `/tmp/r<n>-<name>/`. After an engine change, `swift test` and `./check-frames` (which must print `1149 frames, 0 differ`) are run before the round is drawn. Three things learned in rounds 5 and 6: an agent is told what is approved and must not change (round 6's map agent restyled the approved place names on a rule and had to restore them); I draw the stills and look at them myself before reporting, cropped to the part the user will look at; and outside material (guides, text, figures, data) has its license checked before it is used, and a file built from reading is checked by a separate reader against the sources for close wording and order.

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
8. **A scene is never dusk and gloom.** It has a time of day and a light of its own. Settled in the review of round 1 of the target frames spike.
9. **The individual is a new build of figure,** not the cast's person: five or six heads tall, proportioned, posable, with real hands. Settled in the reviews of rounds 1 and 2.
10. **The subject of a scene pops, and its background is desaturated.** Settled in the review of round 2.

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

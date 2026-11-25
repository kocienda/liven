# The rig spike: what the engine could not say

Three built-in members, the `kid`, the `laptop` and the `folder`, rigged by hand in scenes with today's groups, states, moves and clocks, to test the five rows of `briefs/liven-prop-rig-brief.md`'s [B02]: parts, poses, gestures, slots and sockets. These are throwaway drawings in the Tooled manner, in the `tooled` style. Nothing under `Sources/`, `Tests/`, `Examples/` or `docs/` changed.

## The pictures

PNGs are ignored by the repository; each is drawn by the command beside it, from the worktree root, after `swift build --product liven`.

| Picture | Command |
|---|---|
| The kid's three poses | `.build/debug/liven still spikes/prop-rig/kid.liven --state rest --out /tmp/kid-rest.png` (and `--state wave`, `--state hips`) |
| The kid's poses and gestures, day | `.build/debug/liven still spikes/prop-rig/kid.liven --strip 0.8,6.2,12 --out /tmp/kid-poses-day.png` |
| The kid's wave, night | `.build/debug/liven still spikes/prop-rig/kid.liven --strip 2.6,4.2,8 --style tooled-night --out /tmp/kid-wave-night.png` |
| The kid's walk, night | `.build/debug/liven still spikes/prop-rig/kid.liven --strip 6.4,8.0,8 --style tooled-night --out /tmp/kid-walk-night.png` |
| A stride, full size, for the hips | `.build/debug/liven still spikes/prop-rig/kid.liven --at 6.6 --out /tmp/kid-stride.png` |
| The blink | `.build/debug/liven still spikes/prop-rig/kid.liven --at 5.55 --out /tmp/kid-blink.png` |
| Edge per part, day | `.build/debug/liven still spikes/prop-rig/kid.liven --strip 2.6,7.4,8 --out /tmp/kid-part-day.png`, and `--at 3.4 --width 2560` for the close look |
| Edge under the member, day and night | `.build/debug/liven still spikes/prop-rig/kid-edge-under.liven --strip 2.6,7.4,8 --out /tmp/kid-under-day.png` (and `--style tooled-night`), and `--at 3.4 --width 2560` |
| The socket's place down the scene | `.build/debug/liven trace spikes/prop-rig/kid.liven lolly --key at --every 1` |
| Both laptops typing | `.build/debug/liven still spikes/prop-rig/laptop.liven --at 1.6 --out /tmp/laptop-open.png` |
| Open to closed, day | `.build/debug/liven still spikes/prop-rig/laptop.liven --strip 2.9,3.7,9 --out /tmp/laptop-close-day.png` |
| Closed to open, night | `.build/debug/liven still spikes/prop-rig/laptop.liven --strip 4.5,5.3,9 --style tooled-night --out /tmp/laptop-open-night.png` |
| The dial's line at rest | `.build/debug/liven still spikes/prop-rig/laptop.liven --at 0.2 --out /tmp/laptop-rest.png` |
| The dial's value down the scene | `.build/debug/liven trace spikes/prop-rig/laptop.liven lid-dial --key scale --every 0.25` |
| Two folders in their poses, day and night | `.build/debug/liven still spikes/prop-rig/folder.liven --strip 0.8,6.4,12 --out /tmp/folder-day.png` (and `--style tooled-night`) |
| Both open, the document between back and flap | `.build/debug/liven still spikes/prop-rig/folder.liven --at 3.0 --out /tmp/folder-both.png` |

## The running list

Each entry: what was wanted, what was written instead, and what it cost.

### The kid (`kid.liven`, `kid-edge-under.liven`)

1. **A rigged member in a prop file, used twice.** Wanted: the rig (parts as groups, poses as states, the poses' `go`) written once in `props/kid.toml` and used as two kids. A prop file refuses every piece of it, each by name when `liven check` reads it:
   - `[group.head]`: ``prop `try-groups`: `group` is not a key here (known: about, bingo, form, height, label, lines, params, shape, template)``
   - `[state.wave]`: ``prop `try-state`: `state` is not a key here (known: …)``
   - `[[go]]`: ``prop `try-go`: `go` is not a key here (known: …)``
   - a prop shape `in` another: ``` `prop flat: shape[1].in` is not a key here: a prop's shape cannot have `in`, `on`, `prop` or `tuck`, which belong to the scene that uses it ```

   What does work from outside: a scene's `[state.<name>]` may name a prop's shape as `"kid-a/face"` and the use itself as `"kid-a"`, and a scene's `frame` formula may read `at('kid-b/face')`. So a scene can pose a flat prop's shapes one at a time, but none of them turns about a joint with another, since the prop cannot group them. Written instead: the rig stays in the scene (`kid.liven`, groups at lines 51–114). Cost: the rig exists once per scene, and a second kid is a second copy of every group, state and shape; `kid-edge-under.liven` is that copy, 512 lines for one change.

2. **A part placed in the member's drawing space.** Wanted: a part written where it is drawn, with only its joint said. Written instead: every path keeps the prop's 300 × 480 box and stands at minus its part's joint (`at = [32, -60]` on the left leg, `at = [0, 88]` on every path of the head, `kid.liven` lines 152–206 and 338–423), and discs and lines inside a part are written in the part's own space with their numbers moved by hand (ears at `-54`, not the prop's `-142`; freckles at `"= -34 + …"`, not `"= -122 + …"`). Cost: every number of a moved part was rewritten by subtracting the joint, a place a mistake hides; a group with a `pivot`, or a part whose origin is named apart from where its shapes' numbers are written, would remove it.

3. **Poses.** Wanted: `wave` and a second pose, each changing joints and the face. Said well: `[state.wave]` and `[state.hips]` (lines 118–134) set group tilts and morph the `brows`, `lids` and `mouth` paths by `d`, reached by three `[[go]]` (lines 136–150); the morphs pair with no complaint, the open lines of a brow and a mouth blend through their split segments, and the elbows and shoulders turn with no gap (the shoulder hidden under the shirt, the elbow a round tube end over the sleeve's). Cost: none in the scene; the pose names are the scene's, so they belong to the member only once the member can carry them (entry 1).

4. **Gestures.** Wanted: a blink, a nod, a wave of the hand, a walk on a loop. Said: the nod is an `accent` with `by` on `head` (line 103), the hand's wave an `accent` swinging `tilt` on `forearm-right` (line 98), the blink a `blink` on the eyes inside a `loop` clock of span 3 on a group `eyes` made only to hold the clock (lines 105–108, 385–393), and the walk two leg groups with three moves each under a `stride` group on a `loop` clock with `start` and `count` (lines 56–77). Each reads well in the strips. Cost: a gesture is acts written on the parts by hand in the scene, not a name a use can play (`kid-a` cannot be told `blink`); the blink and the walk each need a group whose only job is to carry a clock; and the walk is fixed in the scene's time by its clock's `start`, so walking at another moment is an edit to the clock, not a second use of a gesture.

5. **Gestures beside poses.** A `go` may not change a thing under a clock (`docs/liven.md`, "Clocks"), so the legs, which loop, can never be posed by a state, and the arms, which are posed, cannot swing on the walk's loop. Written instead: the arms hang still while the legs walk. Cost: a walk with swinging arms needs the arms' swing written as plain acts at the scene's times, four passes by hand, or a pose that is a state inside a looped gesture, which the engine has no way to say.

6. **The socket.** Wanted: a lolly that stays in the right hand through `rest`, `wave` and `hips`. Said: a group `lolly` with `frame = { at = "= at('hand-right')" }` (lines 110–114), which `liven trace … lolly --key at` shows following the hand up to `[99.65, -146.66]` at 3 s and back. Two costs: it had to be put `in = "kid"`, or its formula would read the hand in the frame's space and it would need the kid's `scale = 1.25` written again by hand; and its tilt is fixed (`tilt = 24`), since following the hand's angle as well would be a second formula. In draw order it was put between the shirt and the right forearm (`kid.liven` lines 265–296), so the stick passes over the shirt and under the hand: scene content set among a member's parts, which only file order can do. A prop's shapes are contiguous, so a socket on a prop's hand could not be drawn under its fingers.

7. **The light edge on moving parts.** The engine draws a shape's edge before the first shape of its own group (`Scene.edgeStarts` takes the shape's immediate parent), so in a rig each part's edge is drawn before that part, over whatever is behind it: the left forearm's edge falls on the shirt, the raised forearm's on the sleeve. That is the default with nested parts (`kid.liven`). Drawing it once under the whole member, as an unrigged prop does, cannot be said directly. Written instead (`kid-edge-under.liven`, lines 142–251): every outline that carries an edge written twice, an edge carrier at the top of the file in its part with `edge = true`, and the shape itself after with none. Cost: twelve outlines duplicated, and while a part moves the carrier's wobble, seeded by its own id, is not the shape's, so a sliver of the carrier's dark line shows beside the raised forearm (`--at 3.4 --width 2560`). Read side by side, the per-part edge is the better drawing: on the night ground the under-member forearm runs into the shirt with nothing between them, while per part a thin light edge parts the forearm from the shirt and the sleeve, as pieces of hide laid on one another. The per-part rule the engine already has is the one a rig wants.

8. **Draw order across parts.** The upper arms are drawn behind the shirt and the forearms in front of it (sleeves at lines 208–227, forearms at 298–336), which a group cannot say about itself: a part's shapes are placed in the file's order around other parts' shapes. In a scene that is free; in a prop it would need the same freedom, a part's shapes not contiguous.

### The laptop (`laptop.liven`)

9. **A hinge seen from the front.** Wanted: the lid turning shut about its hinge. A front view has no turn to draw: a lid closing toward us is the lid foreshortened, edge-on at the middle of the trip, and then its back lying over the keys. Written instead: a two-number `scale` on the `lid` group, its origin at the hinge, from `[1, 1]` through `[1, 0.02]` to `[1, -0.36]` (`laptop.liven` lines 101–115). Cost: a two-number scale stretches what is drawn, so the lid's lines thin with its height, its horizontal cuts at 0.36 of their width once shut, while its sides keep theirs (the strip from 3.4 s on). A hinge wants either a turn the engine draws in depth or a lid whose outline is morphed by `d`, keeping its line true; the second already exists for a path and would not carry the slot's content with it.

10. **A flip at edge-on, posed by states.** Wanted: the screen facing us until the lid is edge-on, then its back. A state blends every value it changes across its go, so one go to `closed` fades the back in over the whole trip while the screen still shows. Written instead: two gos each way, through `shutting` (edge-on, back hidden) on the way shut and `opening` (edge-on, back shown) on the way open, four states for two poses (lines 101–139). Cost: the second go of each pair still fades the back over its 0.3 s, so the screen shows grey through the back for a frame or two (3.4 s by day, 5.0 s and 5.1 s by night); and the extra states are bookkeeping no pose list would name.

11. **The dial** (the brief's first open question). Wanted: one number from 0 to 1 for how far the lid is open, with no state. Said: `let open` and `let lid_y` in the scene's `bingo` block, worked out from `t` (lines 22–27), the lid group's `frame = { scale = "= [1, lid_y]" }` (line 224) and the back's `frame = { opacity = "= if lid_y < 0 then 1 else 0" }` (lines 295, 303); `liven trace … lid-dial --key scale` reads it back. Against `go`: the dial switches the back at the exact crossing, so it flips clean where the states fade (compare the two at 3.4 s and 5.0 s), and it needs one number where the states needed four pictures. What it lacks: its timing is written in formula text, so the timeline shows no bar for the close and a drag cannot move it; it is a value of the scene, not of the member, since a prop's params are filled in when the file is read and cannot change in time; and it is one of a kind: the kid's poses are not a number. So the dial is the right shape for a member's one continuous control (open, fill, volume), beside poses for its named pictures, and it wants a home in the member and a bar on the timeline.

12. **A group under a `frame` scale draws heavier lines.** At 0.2 s, with both lids at `[1, 1]`, the dial laptop's lid (its case, its screen and the ball on it) is drawn with a line well over the left laptop's, and its case loses its light edge (`--at 0.2`). Taking the lid group's `frame` away draws it as the left one is; turning `wobble` off changes nothing; a small scene of a boxed path in a group under a `frame` scale, constant or reading `t`, does not show it. Not run down in this spike: it is a defect in the engine for the engine arc, found here and not worked round, since the dial is meant to look as a pose does.

    *Since fixed in the engine.* The cause was not the `frame` formula: `mix(-0.36, 1, 1)` is one bit short of 1, so the lid's scale was `[1, 0.9999999999999999]`, and a shape in a group that is not one scale was drawn through the whole transform, its line multiplied by every scale above it, the laptop group's 1.7 here, which also hid the light edge under the line. A shape's outline is now stretched by such a group and its line is not (`docs/liven.md`, "Skew, flip and pivot"), which is entries 9 and 21's thinning lines as well.

13. **The slot.** Wanted: scene content on the screen, clipped to it, staying on it as the lid shuts. Said well: a group `slot` in the lid at the screen's center with `clip = "screen"` (lines 91–94), holding a typed line, a blinking cursor and a ball on a `ping-pong` clock (lines 173–191); it scales and flips with the lid and never leaves the screen's outline (the strips). Cost: the slot is a group the rig writes by hand, its origin the screen's center worked out from the box, and the content is written in that group's space, so a scene putting its own content on the screen must know the slot's name and its size (164 × 98 in the box); a member offering a slot by name, with its size, is what a scene would want.

14. **Gestures under a member's clock.** The typing is the keys' `accent` (line 47) under a `keys` group on a `loop` clock (lines 82–85), each key flashing at a random moment of each pass; it reads as typing. Cost, as for the kid's blink: a group made only to carry a clock, and its start fixed in the scene's time.

15. **Wobble while only the content moves.** At 6.0 s neither lid nor base is moving, only the ball on the screen and the blinking cursor, yet both laptops' outlines are bent (`--at 6`); at 0.2 s, with the ball already moving, they are true. What the wobble reads as the laptop moving is not settled here; a rig wants the wobble of a part to follow that part's motion, so a ball on a screen does not bend the case.

16. **A second copy.** The right laptop is the left one written again with every group and id renamed (`laptop-dial`, `lid-dial`, `screen-dial`, …), since names are one set across a scene (lines 210–303): 94 lines for a second laptop, and a clip that names its own copy's screen by hand. A member carrying its rig would make it one `[[shape]]` with `prop = "laptop"`.

### The folder (`folder.liven`)

17. **A slot holding another member.** Wanted: a `document` of the built-in cast inside the folder, rising out as it opens and dropping in as it shuts, passing behind the flap and in front of the back. Said well: a use of the built-in `document` with `in = "folder-a"`, written in the file between the back and the flap (lines 145–176), placed by `at` and `size = 120`; a prop's use keeps its place in draw order, so it is drawn over the back and under the flap, and a state moves the use as one group (`sheet-a = { at = [0, -55] }`). The strips show it at every height in between. Cost: the slot is nowhere in the folder; "inside" is the file order of a scene that knows the folder's shapes one by one, and a scene using a folder prop could not put a thing between the prop's back and its flap, since a prop's shapes are drawn together where its use stands. A member wants a named slot that is a place in its own draw order.

18. **Poses are the scene's, not each member's.** Wanted: two folders, one open while the other is shut. A state is a picture of the whole scene, and a go to it takes every thing any state names to that picture, its written value where the state says nothing. So a go to `b_open` alone would shut folder a. Written instead: a state for each combination of the two folders' poses, `a_open`, `both_open` and `b_open`, with `rest` for both shut (lines 107–143). A go moves only what its picture changes, so `both_open` leaves folder a where it stood; but the states multiply with the members, two poses each over `n` members being `2^n` pictures, and every go must name the pose of every member at once. This is the strongest case for poses held by the member and gone to per use: `go = { use = "folder-b", pose = "open" }`.

19. **The order a pose's parts move in.** Wanted: the flap opens and then the document rises; the document drops and then the flap shuts. A go's `stagger` orders the things it moves, groups by name and then shapes in file order, so the order is set by spelling: the use is named `sheet-a` so it sorts after `flap-a` (lines 121–143). Opening comes out right; shutting comes out in the same order, the flap first, so the document drops behind a flap already shut (3.85 s). A pose change wants its parts' order, or its own little timing, written with the pose.

20. **A gesture by a named move.** The bounce as the folder takes the document back is the built-in `bounce` move as an `accent` on the folder's group (lines 90, 99), which carries the flap and the document with it. A named move is the nearest thing today to a gesture, and it reads well; its cost is that the scene times it by hand to land after the document drops (4.35 s and 5.75 s), and that the folder cannot carry a gesture of its own, only the scene's moves and the built-ins.

21. **A front fold seen from the front** is the hinge of entry 9 again: the flap leans toward us by a two-number scale about its fold, and its stitch's dashes and its plate's outline thin with it (`--at 3.0`).

22. **Templates do not chain.** A template that says `like = "cut"` is refused (`` `shape[0].kind` is missing ``), so the folder's five templates each repeat the cut's five keys (lines 24–83). Small, but every part of a rig wants the member's one cut and differs only in its path and its place.

23. **Names: a state is letters, digits and `_`** (`a_open`), while a thing is lowercase words joined by hyphens (`flap-a`); a pose list for the engine arc should take one spelling for both.

## What is in the folder

- `kid.liven`: the `kid`, rigged as nested parts, in three poses (`rest`, `wave`, `hips`), with a nod, a wave of the hand, a blink and a walk, holding a lolly at a socket; the light edge drawn per part, the engine's rule.
- `kid-edge-under.liven`: the same kid with the light edge drawn once under the whole member, by edge carriers, to compare.
- `laptop.liven`: two `laptop`s, a base and a lid on a hinge whose screen is a slot; the left posed by states, the right by one dial.
- `folder.liven`: two `folder`s, a back, a tab and a flap that opens at its fold, each holding a built-in `document` in its slot, in their own poses.
- `notes.md`: this list.

The commands that draw each picture are in the table above.

## The five rows of [B02]

Each row of the brief's table, with the verdict: the engine needs it, a convention is enough, or the row is dropped.

| Row | Said by today's scene | Not said, or said badly | Verdict |
|---|---|---|---|
| Parts | Nested groups with their origin at the joint turn cleanly, and parts' shapes interleave in file order (`kid.liven` 51–114, 208–227, 298–336) | None of it in a prop file (entry 1); every number of a part rewritten by minus its joint (entry 2, `kid.liven` 158, 354); a second member is a second copy (entries 1, 16, `laptop.liven` 210–303) | **The engine needs it**: groups inside a prop, a prop's shape `in` one, addressed as `<use>/<part>`, and a part's origin named apart from its shapes' numbers |
| Poses | States that tilt parts and morph the face read well (`kid.liven` 118–150) | Scene-wide states multiply by combination (entry 18, `folder.liven` 107–143); a flip needs extra states and still fades (entry 10, `laptop.liven` 101–139); the parts' order is the names' spelling (entry 19, `folder.liven` 121–143) | **The engine needs it**: states inside a prop and a go per use, `go = { use, pose }`, with the order of the pose's parts written with the pose |
| Gestures | Accents, `blink` and moves under clocks read well (`kid.liven` 56–77, 98, 103, 105–108; `laptop.liven` 82–85; `folder.liven` 90, 99) | Each is acts written by hand on the parts, fixed to the scene's time by a clock's `start`, needing a group made to carry the clock (entries 4, 14, 20); a looped part cannot be posed (entry 5) | **The engine needs it**, after poses: a prop's named gestures over its parts, played by a use at a time, their clocks running from the play |
| Slots | A clipped group carries content that scales and flips with its part (`laptop.liven` 91–99, 173–191); a use set in file order sits between a member's shapes (`folder.liven` 157–162) | The slot is the scene's group, its center and size worked out by hand (entry 13), and a prop's shapes are drawn together, so nothing can go between a prop's back and its flap (entry 17) | **The engine needs it**: a named slot in the member, a place in its draw order and a clip, with its size, that a scene's shapes and uses can be `in` |
| Sockets | A `frame` formula reading `at('hand-right')` follows the hand through every pose (`kid.liven` 110–114), and `at('<use>/<id>')` reads a prop's shape from outside (entry 1) | The follower must be put in the member's group to share its scale, its tilt is fixed, and its draw order among the member's parts needs the slot's freedom (entry 6, `kid.liven` 265–296) | **A convention is enough**: a socket is a named shape at the point (`hand-left`, `hand-right`), read by `at`; drawn among the parts, it is a slot. The row is dropped as engine work |

## The open questions

- **The dial.** Wanted, beside poses, not instead of them. One number for how far a lid is open drives the scale and the flip at the exact crossing (`laptop.liven` 22–27, 224, 295, 303), where the four states of the left laptop fade the back in over a frame or two (`laptop.liven` 101–139). Settled by the two laptops side by side in `--strip 2.9,3.7,9` by day and `--strip 4.5,5.3,9 --style tooled-night`, at 3.4 s and 5.0 s. It wants to be the member's, a param that may change in time, with a bar on the timeline; today it is the scene's, in formula text (entry 11). The kid has no dial: poses are named pictures, a dial a member's one continuous control.
- **Where a moving part's light edge is drawn.** Per part, today's rule, unchanged (`Scene.edgeStarts` takes the shape's own group). Settled by `kid.liven` against `kid-edge-under.liven` in `--strip 2.6,7.4,8` on both grounds and `--at 3.4 --width 2560`: per part, a thin light edge parts the raised forearm from the shirt and the sleeve; under the member, the forearm runs into the shirt on the night ground, and the carriers cost twelve duplicated outlines and a sliver of mismatched wobble (entry 7, `kid-edge-under.liven` 142–251). [F06] asks for no engine work, only a sentence in the manner.
- **Whether sockets need the engine.** No. Settled by `liven trace spikes/prop-rig/kid.liven lolly --key at --every 1`, which shows the lolly on the hand through `rest`, `wave` and `hips` (entry 6). What a socket could not say, its place among the member's parts in draw order, is the slot's work.

## The drawing rules of [B04], as they held up

- **A limb is a tube with round caps, or a part that overlaps its neighbor at a round joint.** Held. The arms are `tube`s (`kid.liven` 42–47); the upper arm's turn is hidden under the shirt and the forearm's round end over the sleeve's (`kid.liven` 210–227, 300–336), so `wave` and `hips` open no gap. A leg starts high, under the shorts, so its swing opens none at the hip (`kid.liven` 152–206). Add: the overlap is a draw-order rule as much as a shape rule (entry 8).
- **Each part that moves is its own shape or group.** Held, everywhere: the kid's limbs and head, the laptop's lid and keys, the folder's flap (`kid.liven` 51–114, `laptop.liven` 78–99, `folder.liven` 87–103).
- **A face's brows, lids and mouth are single paths, so a pose morphs them.** Held. Each is one open path (`kid.liven` 395–423) and both poses morph all three with no complaint (`kid.liven` 122–124, 132–134).
- **New: a part seen hinged from the front is drawn foreshortened**, and a two-number scale thins its lines across the fold (entries 9 and 21, `laptop.liven` 101–115, `folder.liven` 107–119). Draw a hinged part with few lines running across the fold, or morph its outline by `d`, until the engine can keep a line's width under such a scale.
- **New: the light edge is per part** (the open question above), so each part that carries one should be drawn on what lies behind it, never flush with it.

## A first list of part and pose names ([B05])

Taken from what the three members used. A pose's name is one lowercase word where it can be, so the spellings of entry 23 never meet; `rest` is every member's picture as written.

| Class | Parts | Slots and sockets | Poses | Gestures | Dial |
|---|---|---|---|---|---|
| Person (`kid`) | `head`, `eyes`, `brows`, `lids`, `mouth`, `arm-left`, `forearm-left`, `arm-right`, `forearm-right`, `leg-left`, `leg-right` | sockets `hand-left`, `hand-right` | `rest`, `wave`, `hips` | `blink`, `nod`, `wave`, `walk` | none |
| Device (`laptop`) | `base`, `keys`, `lid`, `case`, `back` | slot `screen` | `rest` (open), `closed` | `type` | `open`, 1 open to 0 shut |
| Container (`folder`) | `back`, `tab`, `flap` | slot `inside`, between the back and the flap | `rest` (shut), `open` | `take`, the bounce as it takes a thing back | none |

`wave` is both a pose and a gesture of the person: the pose raises the arm, the gesture swings the forearm, and the scene plays the second inside the first (`kid.liven` 98, 118–120). A sign, the fourth class of [B05], was not rigged here.

## The proposed engine work, in order

1. **Groups inside a prop.** A prop file takes `[group.<part>]` and a prop's shape `in` one, in the prop's own draw order, a scene addressing each as `<use>/<part>`; a part's origin named apart from where its shapes' numbers are written, so the box's numbers stand (entries 1, 2, 8). Beside it, templates that chain (entry 22). Everything below stands on this.
2. **Poses inside a prop, gone to per use.** `[state.<pose>]` in a prop, and `go = { use, pose }` in a scene, which moves that use alone (entries 1, 18); a pose carrying the order of its parts, or its own timing, both ways (entry 19); one spelling for pose and part names (entry 23).
3. **Slots.** A named slot in a prop, a place in its draw order and a clip with its size, that a scene's shapes and prop uses can be `in` (entries 13, 17).
4. **Gestures.** A prop's own named gestures over its parts, played by a use at a time, their clocks starting from the play rather than the scene's time (entries 4, 14, 20), and a looped gesture that can run on a posed part (entry 5).
5. **The dial.** A param that may change in time, set from a scene by a move and shown as a bar on the timeline (entry 11).
6. **Two defects, fixed on their own:** a group under a `frame` scale drawing heavier lines and losing its light edge (entry 12), which must be fixed before the dial; and the wobble that bends a member while only its slot's content moves (entry 15).
7. **Later, if the drawing rule above is not enough:** a line that keeps its width under a two-number scale, for hinges seen from the front (entries 9, 21).

The light edge of [F06] and the socket row of [B02] need no engine work.

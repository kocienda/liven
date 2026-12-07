<!-- tug-brief: fb11eb64 -->
# A skeleton and forms

**Purpose:** A figure in depth is posed today by a block of formulas in its own file, which carries its own camera and costs far more to read than the arithmetic in it. This piece makes a skeleton and the solid forms on it the engine's own, so a member states its joints and what it does, and the engine works out where everything lands.

It is the sixth piece of `briefs/liven-engine-in-depth-brief.md`, cited here as the direction, and follows `briefs/liven-member-in-member-brief.md`.

---

## Purpose {#purpose}

The user, 2026-12-06: "the foreground objects that carry the action in a scene are fully 3D", and of the kinds: "Worked outlines for the limbs might be right. we should decide on these different buckets for objects... This should be a built-in part of the engine."

The depth mannequin proved the figure (`notes/liven-method.md`, "The depth mannequin spike"): a skeleton in depth through one camera, with flat flesh, reads as one solid body at every angle. It proved it in formulas.

---

## Evidence {#evidence}

**[F01] The skeleton is formulas in the member.** — `notes/liven-method.md`, "The inventory": every joint is a `let`, kept as `[sx, sy, depth, scale]` and read by `pt`, `dz` and `kd`; the member's block of 152 definitions holds the camera, the route, the feet, the legs, the arms and the trunk's joints; a joint as four numbers and the member's own camera are both on that spike's Faked list. **(read from the notes)**

**[F02] Its cost.** — The direction's [F04]: 2.9 ms of wall and 29 ms of processor time to read a frame of one individual on a route, about 1 ms to draw it. **(read from the notes, not measured again)**

**[F03] What already reads as a solid.** — A `limb` by its two ends with `lit`, order by `frame.z` from depth, the third tone for a far limb and `floor` for the contact shadow, all approved (`notes/liven-method.md`, "The figure in depth"). A limb is already a form drawn by its outline. **(read from the notes)**

**[F04] What the spike could not say.** — Still open in the Faked lists: a mass that is wide and deep, drawn as a limb whose width is worked out; a mark that knows its part's front from its back, shown by a test written on each mark; a route as eight point params, because a `let` that reads a list is never kept; a member that sits on another; a slot placed by a formula. **(read from the notes)**

**[F05] A rig's joint is two numbers and a pose is flat tilts.** — The direction's [F09], and `notes/liven-method.md`: the flat individual's poses "are tables of flat tilts. What a pose is on a skeleton in depth has not been asked." **(verified for the joint; the poses read from the notes)**

**[F06] The approved hand is built of limbs and paths through points, on a projection of its own.** — `spikes/hand-in-depth/`, approved at round 4 and carried into the individual at round 10, with its bones' capsules as `limb`s and its nails and webs as paths `through` points, its turn, tip and curl read under `frame`. Every joint is carried through a basis the member writes by hand (`EX`, `EY`, `EZ`, `pv`, `pd`), and the hand exists twice, in the spike's own file and in the individual (`briefs/liven-depth-y-up-brief.md` [F03], [F04]). **(verified by reading)**

**[F07] Two members meet only in a movie.** — `notes/liven-method.md`, "Where the pieces do not join": a member's shape cannot say `cast-member`; a movie may put one sprite `in` a slot or a part of another, which follows that part. A head and two hands as sprites of their own would cost three more uses of the whole individual for each person, each with all but one part hidden, and the individual cannot hide all but its head. **(read from the notes, which tested it)**

---

## Decisions {#decisions}

**[B01] A skeleton is the engine's.** Joints, each with a parent and a place at rest in depth; a pose as a turn at each joint; the engine works out every joint in the world once a frame. A reach of two bones to a target, for a leg to a planted foot and an arm to a thing held, and a look toward a point, for a head and for eyes, are the engine's too.

**[B02] A member states joints in depth and a pose states turns.** A rig's part may give its joint three numbers and a pose may turn a part about any axis. A member whose joints have two numbers is flat and reads as today ([F05]), so every rigged member of Neomod's cast is unchanged.

**[B03] Forms are drawn by the outline the camera sees.** Three to begin with: a *limb* between two joints, round about each end, which today's `limb` becomes with its ends in the world; a *ball*; and a *block*, a mass with a width and a depth of its own, for a chest, a pelvis and a shoe ([F04]). The engine works each outline out from the camera; a member gives measures and never a projection.

**[B04] The kinds an individual is made of.**

| Part | Kind |
|---|---|
| Limbs, neck, trunk, feet | Forms |
| Hands | Forms and outlines as approved ([F06]), riding the wrist |
| Head, hair, ears | Mesh, by `briefs/liven-mesh-kind-brief.md` |
| A garment's marks, a shoe's toe, a pocket | Flat, laid on the form they belong to |
| What is held, a chair, a table | Each its own kind, by what the scene needs of it |

**[B05] A form knows its front from its back, and its lit side from its shade.** A flat mark laid on a form says which side it is on and is shown when that side faces the camera. A form's two tones split away from the light as a limb's `lit` does, with the third tone for what is far, by `docs/neomod.md`, "Light".

  Read as built (2026-12-06), where the plan's letter and its purpose parted: a ball's split line stands `(lit − 0.5)` of its diameter from its center *away* from the light, as a limb's band does, so a larger `lit` lights more of it (the plan said "toward the light", which would light less); a block's `lit` is the switch that turns its face tones on, its number unread, since a block's faces are lit or not by the way they turn, and `shade` defaults to its color's shade at the light's amount as a limb's does; a mark's plane turns both its x and its y with the normal by the shortest turn from +z (the plan turned x alone, which lays a top or bottom mark edge-on), a back mark's turn the half turn about y; `far` is in member px, as every width of a form is. A flat shape in a part in depth with no `over` is refused, so the skeleton tests' filler discs became balls.

**[B06] A route is a thing.** A path on a floor that a figure is carried along by one number, with its heading read from it, in place of eight point params ([F04]).

**[B07] The hand is put on the engine's joints, and its own projection is taken out.** It arrives here already right-handed with y up (`briefs/liven-depth-y-up-brief.md`). Here it leaves the individual to become a member of its own, which the individual holds twice (`briefs/liven-member-in-member-brief.md`); its bones become joints of the skeleton, its hand-written basis ([F06]) goes, and the engine's camera draws it. The round on its views past the edge and `point`'s cleanups follows, in the spike. It is not redrawn: its words, measures, shapes and the look of every pose stand, and its stills compare equal where the camera is the one it was drawn under. The rule is `notes/liven-method.md`'s: approved work is carried forward as its own files.

**[B08] Bingo drives, and reads back.** A formula moves a joint's turn, a route's number or a reach's target, and may read a joint's place in the world or on the frame. The values a formula can hold gain a turn and a transform beside the point in depth it has.

**[B09] The checks.** The depth mannequin's scene written again on the engine's skeleton, as a fixture under `Tests/LivenKitTests/Fixtures/` and never a path into `spikes/`: a planted heel that holds the floor as round 3's did, to 0.3 px; a frame read at or under round 2's 0.9 ms with round 3's route and turn in it; the turnaround at eight headings as a look. `./check-looks` with 0 differing among the existing looks.

---

## Open Questions {#open-questions}

- **Whether a block's outline is good enough for a trunk.** Round 3's trunk was two limbs whose width followed the heading, and its seams were the session's own complaint. Whether a block reads as a chest at three quarters is a drawing question, and one round of the individual's spike on this piece settles it. *Still open (2026-12-07):* the engine draws a block as the rounded hull of its eight corners, its seen faces toned by the light, and the fixture's chest and pelvis are blocks; whether they read as a chest and a pelvis at three quarters is `individual-in-depth`'s round 1, which this arc gives the means and does not answer.
- **What a pose is in depth.** `sit` and `present` are needed first (`notes/liven-method.md`, "Next", item 10). Whether a flat pose's tilts carry over as turns about one axis, with the rest added, wants one pose written both ways. *Settled in the work:* yes. On a part or a use in depth, `tilt = a`, however given, is a further turn `Rz(−a)` after the part's `turn`, since flat tilt turns clockwise in a y-down frame; `at`, `scale` and `skew` there are refused. `Tests/LivenKitTests/Fixtures/skeleton/pose.liven` writes one pose as tilts and as turns, and its joints land in the same places. So `sit` and `present` are written from the flat individual's tilts, with the turns out of the picture's plane added.
- **The hand on the engine's joints (settled 2026-12-07: not in this arc).** The hand stays the held member Step 9 made, on its own basis, equal to its references; making it a member in depth was withdrawn after reading the engine against the hand. It needs four things first. (1) A part of a member in depth takes no `scale`, so neither `hand-form` (scaled `[SG·HK, HK]`) nor `held-side` (whose `frame.scale = [$mirror, 1]` is how the individual's poses turn over what a hand grips, used by `individual.liven`, `pose-hands.liven` and `pose-figures.liven`) can exist, and nothing else mirrors flat content a member in depth holds. (2) A form takes no `clip`, `op` or `frame.from`/`frame.to`, so the hand's lines and nails, clipped to the union of its flesh, stay flat shapes at the member's top level reading `joint_seen`, which a member in depth must allow. (3) `joint_seen` takes its part's name only as a literal, and a `let` that reads a joint reader is never kept per moment, so the hand's per-finger lists would be worked out on every read (the hand's file records a load going from 10 s to 63 s the last time a hand formula read the scene); a reader-reading `let` kept once per moment is the fix. (4) The plan's "a left hand's x times −SG" does not hold: the left hand's root already carries `side-left`'s mirror, so both hands' joints are the same (x = −X) and the view is `Rz(180)·Rx(P)·Ry(−T)` for both. Worked out but not built: each finger a knuckle part turned `Rz(s)·Ry(−β)`, `tan β = 0.035·kx·cos s`, then bends about x; the thumb `Ry(OP)·Rz(−AB)·Ry(90 − r)`; the knuckles' shift with the curl is not a rigid joint, about 1 px.

---

## Non-goals {#non-goals}

- **The head.** The next piece.
- **Physics on a skeleton.** No ragdoll, no cloth.
- **Motion capture or imported animation.**
- **Putting the flat cast on skeletons in depth.** The direction's non-goals.

---

## Exit {#exit}

**An arc.** Its first steps, in order: the skeleton, the reach and the look in the engine, tested by numbers; a rig's joints and poses in depth, flat rigs unchanged; the three forms and their outlines; fronts, backs and tones; the route; Bingo's turn and transform and its readers of a joint; the fixture, the looks and the reading. The spike `individual-in-depth` of the method's item 6 opens on it afterward.

# Jauntiness of movement: the laws, the dial and the complete set

**Purpose:** Neomod is jaunty in how a thing is drawn and not yet in how it moves. Liven's 21 moves and 12 behaviors are what accreted, not what was designed: most move a rigid box in a straight line for a fixed time. This brief says what jauntiness of movement is, writes the twelve principles of animation as laws in Liven's own terms, and decides the complete set of moves and behaviors built from them. It is a direction brief: it carries no arc. Five briefs carry the arcs and point here for what they share.

---

## Purpose {#purpose}

The user asked for "precise statements of these principles *in our terms* in ways that we can directly apply to animate in Liven", and of the sketch that answered: "We need to write this down as laws we can follow from this point forward." Of today's built-ins: "nothing is *official or final* about the 21 moves and 12 behaviors we have now. That's just the random set of things we wound up with through a process of incremental accretion." Of the six mechanisms the engine lacks: "Let's add all this support to the engine. All six!" And of the complete set: "Let's do *all* of this. We need to document everything here wonderfully so the engine can make proper use of all this richness."

The definition the user called the money statement, and which every built-in is held to:

> A move that passes all three of the intent, weight and settle tests is jaunty. A move with a flourish and no weight is decoration.

- **Intent.** You can see what the thing is about to do before it does it.
- **Weight.** It takes the time and force its size and material ask for.
- **Settle.** It comes to rest as what it is made of.

The five arcs, in the order they run:

| | Brief | Arc | What it lands |
|---|---|---|---|
| 1 | `briefs/liven-jaunt-dial-brief.md` | `liven-jaunt-dial` | the laws as a document, the credits, the `jaunt` dial, the anticipating curves, time from distance and weight |
| 2 | `briefs/liven-jaunt-strike-brief.md` | `liven-jaunt-strike` | a strike from an act, stretch by speed, overlap along the rig |
| 3 | `briefs/liven-jaunt-behaviors-brief.md` | `liven-jaunt-behaviors` | the 27 behaviors |
| 4 | `briefs/liven-jaunt-moves-brief.md` | `liven-jaunt-moves` | the 45 moves and the `travel` role |
| 5 | `briefs/liven-jaunt-manner-brief.md` | `liven-jaunt-manner` | Neomod's settings, the cast's gestures, the assistant's instructions, the app, the examples |

The sketch said 40 moves and 26 behaviors. Counted from its own tables they are 45 and 27; the tables stand and the totals were wrong.

---

## Evidence {#evidence}

**[F01] A named move is one act and a curve.** A move file gives a `role`, which is "enter, leave or accent" and nothing else, a `dur`, an `ease` and `[acts]`. A role other than accent holds exactly its one act (`Sources/LivenKit/Moves.swift`, lines 58 and 96). There are 21: ten enter, six leave, five accent (`pulse`, `shake`, `wiggle`, `bounce`, `flash`). There is no named move for a trip from one place to another. **(verified)**

**[F02] No curve starts backward.** `Curve` has `linear`, the four powers in three directions, `back` (which is `outBack`: it passes its mark at the end), `bounce`, `elastic`, the springs and a cubic bezier (`Sources/LivenKit/Curve.swift`). A spring is already written as a table, `ease = { spring = { bounce = 0.3 } }`. **(verified)**

**[F03] Every built-in move's time is fixed.** Each `dur` is a number from 0.35 to 1.6 s whatever the distance or the thing (`liven moves`). A move file works out `=` arithmetic over its params, as `from = ["= $dx * $frame_w", …]` does. **(verified)**

**[F04] Leaves are straight lines, fades and shrinks.** `move-out` and `fall` are an `exit` by an offset on `in-cubic` or `in-quad`. No enter or leave arcs. `move` has `arc` and `along`; `fly` and `exit` have neither. **(verified from the acts table and the move files' acts)**

**[F05] A style already has a `[motion]` table.** It holds five times and turns, `flight`, `tuck`, `clear`, `move` and `spin`, and refuses any other key (`Sources/LivenKit/Style.swift`, line 545). Neomod's `style.toml` writes none of it. **(verified)**

**[F06] Materials and strikes landed.** A thing names a material of five numbers; `material`, `impact` and `squash` read it (`46344311`, `docs/liven.md`, "Materials: what a thing is made of"). `squash` "starts at `give` times the struck speed over 1000 px/s, held to 0.5, and falls away over 0.8 s". `impact` and `squash` are body readers: they answer for a simulated body alone (`Bingo.strikeReaders`, `bodyReaders`). All 166 members of the built-in cast name a material. **(verified)**

**[F07] A go staggers in file order.** A `[[go]]` takes `stagger`, "the seconds between one thing it moves and the next", and "moves only the things whose picture changes, groups first in name order and then shapes in the file's order". A face has its own `order` and `stagger`. A member in depth keeps its parts "in parent order" (`SkeletonRig.swift`). **(the go's order verified in `docs/liven.md`; whether a flat rig's parts know their parents was not read)**

**[F08] The twelve built-in behaviors are formulas and physics.** Seven by `frame` formulas (`orbit`, `follow`, `look-at`, `wiggle`, `drift`, `bob`, `ripple`), `ride`, and four by physics (`fall`, `bounce`, `spring-to`, `flock`). None reads a thing's own speed to change its shape or angle. **(verified from `liven behaviors`)**

**[F09] The manner already says how its things may move.** `docs/neomod.md`, "Rigging and motion": a part turns about its pivot, slides along its line, swells from where it leaves the body, and a lamp comes on. Rule 8: "Enamel and steel stay true while they move." "Jaunty": "A turn is never given a thing only to make it jaunty." **(verified)**

**[F10] The assistant is already told to stage.** `ClaudeCode.pacing`: "One thing arrives at a time, never several together. A thing lands on its word or just after it, never before." **(verified)**

**[F11] A name can be carried forward.** `Upgrade.values` renames a value under a key in one table (`ValueRename(key:old:new:tables:)`), as `kind = "scene"` became `graphic`. **(verified; that a row can match the key a named move is used by was not tried)**

**[F12] The sources.** Frank Thomas and Ollie Johnston, *Disney Animation: The Illusion of Life*, New York: Abbeville Press, 1981, first edition; reissued by Disney Editions in 1995 under the title *The Illusion of Life: Disney Animation*. John Lasseter, "Principles of Traditional Animation Applied to 3D Computer Animation", *Computer Graphics* 21(4), July 1987, pages 35 to 44, the proceedings of SIGGRAPH '87, DOI 10.1145/37401.37407. The full entries, and what each was checked against, are under [Citations](#citations). **(verified on 2026-12-08)**

---

## Decisions {#decisions}

### The laws

**[B01] The twelve principles are Liven's laws of motion, in Liven's terms.** Each is a rule with numbers, and the numbers are where the arcs start; each arc settles its own by eye on its reel. `g` is a thing's `material('give')`, `r` its `material('ring')`, `w` its `material('weight')`, `j` its `jaunt` [B03].

**Laws that deform a thing. They scale by its material, so hardware does not obey them and never has to be told.**

1. **Squash and stretch.** A thing flattens along the line it is struck on and lengthens along the line it travels, by a share `s` of its size, and keeps its area: its scale is `[1 + s, 1 / (1 + s)]` on those axes. Struck, `s` is `j` times `squash`. Traveling, `s` is `j × g` times its speed over 2000 px/s, held to 0.3. At `g = 0` nothing deforms.
2. **Follow through.** When a thing stops, each soft part carries on by `j × g` times the speed it stopped from over 2000 px/s, as a turn about its joint or an offset, then returns, crossing true about `4r` times within 0.8 s.

**Laws that deform nothing. They apply to everything, and are how hardware is jaunty.**

3. **Anticipation.** Before a thing goes, it goes the other way: by `0.08 × j` of the trip, over the first quarter of its time. A part that turns winds back about its joint by the same share of its turn.
4. **Overlapping action.** The parts of a thing never start or stop together. The part that drives goes first; each part further along the rig starts `0.04 × j` s later for each joint between them, and arrives later by the same.
5. **Slow in and slow out.** Anything driven eases at both ends. Two things do not: a machine on a track may run at a steady speed between its eases, and a thing in free fall speeds up until it lands.
6. **Arcs.** A thing that moves itself, or is thrown, travels a curve that rises `0.15 × j` of its trip's length at its middle. A thing on a track travels its track. A part on a joint already arcs.
7. **Timing.** How long a trip takes says how far and how heavy: a trip's time is its move's `dur` times the square root of its distance over 600 px, times the fourth root of `w`, held between a half and twice `dur`. At `j = 0` it is `dur`.
8. **Secondary action.** A second motion says what the main one says, starts after it starts, ends by the time it lands and is never larger. In Neomod the first choice is a lamp coming on.
9. **Exaggeration.** One number says how far past true every law above goes: `jaunt` [B03].

**Laws for people, not the engine.**

10. **Staging.** One thing moves where the eye should be, and it lands on its word [F10].
11. **Straight ahead and pose to pose.** Poses, states and gos are pose to pose: for anything that must land on a word. `physics` and `frame` formulas are straight ahead: for what follows from it. A thing's `until` is the hand-over.
12. **Solid drawing and appeal.** The manner's and the cast's. Their motion form: a squash keeps its area, and each member has one gesture that is its own.

**[B02] Every built-in is held to the three tests.** A move or behavior that fails intent, weight or settle at Neomod's `jaunt` is not finished.

### The dial

**[B03] `jaunt` is one number, 0 or more, read from the nearest of three places:** a thing's own `jaunt` (a shape, a group, a use, the nearest above it winning as `material` does), else the movie's top-level `jaunt`, else its style's `[motion] jaunt` [F05], else 0. 1 is a manner's full measure; 2 is the most.

**[B04] At 0 everything moves as it does today.** Every law above multiplies by `j`. `tug` writes no `jaunt`, so no Short changes, and no fixture is edited. Every surviving move at `jaunt = 0` is the move it was, held by a test.

**[B05] Material is what kind of response; `jaunt` is how much shows.** `squash`, `impact` and a mesh's own press stay as Materials and Motion left them, untouched by the dial: they are what happens. The moves and behaviors of this work multiply by `j`: they are how it is told.

### The complete set

**[B06] Moves are a grid of what a thing is doing by how that kind of thing moves.** Four roles: enter, leave, `travel` (new) and accent. Five ways: in place; on a track; under its own power; thrown or dropped; built or drawn. 45 moves:

| Way | Enter | Leave | Travel | Accent |
|---|---|---|---|---|
| In place | `fade-in`, `grow`, `pop` | `fade-out`, `shrink`, `burst` | | `pulse`, `flash`, `press`, `jiggle` |
| On a track | `slide-in`, `swing-in` | `slide-out`, `swing-out` | `glide` | `shake`, `nudge` |
| Own power | `hop-in`, `dart-in`, `rise` | `hop-out`, `dart-out`, `sink` | `hop`, `dart`, `step-aside` | `nod`, `wiggle`, `jump`, `lean`, `take` |
| Thrown or dropped | `drop`, `toss-in`, `roll-in` | `fall`, `toss-out`, `roll-out` | `toss`, `roll` | |
| Built or drawn | `build`, `draw-on`, `write-on`, `handwrite` | `take-apart`, `draw-off` | | |

**[B07] Behaviors are three families.** 27 behaviors:

- **Carriage,** how a thing answers its own motion however it was moved: `lean`, `stretch`, `settle`, `trail`, `roll`, `face`.
- **Life,** what a thing does standing: `breathe`, `sway`, `bob`, `hover`, `drift`, `jitter`, `spin`, `tick`, `flicker`.
- **Relation and force:** `follow`, `look-at`, `orbit`, `ride`, `ripple`, `fall`, `bounce`, `toss`, `swing`, `spring-to`, `float`, `flock`.

**[B08] Six names change and one is withheld.** `move-in` is `slide-in`, `move-out` is `slide-out`, `scale-up` is `grow`, `scale-down` is `shrink`, `pop-out` is `burst`, the accent `bounce` is `jump`, and the behavior `wiggle` is `jitter`. A movie that writes an old name is read as today's through `Upgrade` [F11]. `spin-in` still loads and is no longer offered: a turn belongs to a move where it has a reason [F09].

**[B09] The cast's gestures stay the cast's.** `walk`, `wave`, `flap`, `sway`, `grow` and the rest are what one body does. A move or a behavior is what any thing can take.

### Sources and limits

**[B10] Ideas only, in our own words.** The principles are ideas about motion and are applied freely. Every sentence, table and example about them in this repo is written here. Nothing is taken from the book, the paper or any other text about them: no sentence, figure, drawing or worked example. The principles' short names are common terms of the craft and are used. Liven stays MIT.

**[B11] No studio's character, drawing or name appears** in a cast member, an example, a reel, a move, a behavior, a curve, a material or a key. "Disney" is written only inside the book's title.

**[B12] The credit is in the documents and the About panel, not the notices.** `THIRD-PARTY-NOTICES.md` is for work Liven carries, and it carries none of this. The laws' document ends with a Sources section giving [F12] in full and saying what was taken, the ideas, and that no endorsement or affiliation is claimed. The About panel's credits gain one line naming the authors and the book.

### Cost

**[B13] No law makes a resting thing stir.** A settle lengthens a thing's stir by under a second after it lands. Life behaviors stir their thing for the whole movie and are never a default. Every arc says what its work does to the quiet spans (`ChangeSpans`) and holds the target movie's `pictures:` count where `jaunt` is 0.

---

## Citations {#citations}

These are the entries `docs/motion.md`'s Sources section prints [B12]. Each was checked on 2026-12-08 against the records named under it, and no entry rests on memory.

**The book.**

> Frank Thomas and Ollie Johnston. *Disney Animation: The Illusion of Life.* New York: Abbeville Press, 1981. First edition. 575 pages, illustrated, 29 cm. ISBN 0-89659-233-2.

- Checked against Texas A&M University Libraries' catalog record, which gives the title in this order, "New York : Abbeville Press, [1981]", "575 pages : illustrations (some color) ; 29 cm", and four ISBNs: 0896592332, 9780896592339, 0896592324 and 9780896592322. The second pair is the same printing in another binding. This is why two ISBNs are seen for it; the entry gives the first and both are right.
- Some records give 576 pages. The entry follows the library's count.
- The book was reissued with its title turned round: *The Illusion of Life: Disney Animation*, New York: Hyperion (Disney Editions), 1995, ISBN 0-7868-6070-7. This is the edition in print and the title most people know it by. The Sources section cites the 1981 first edition and names the reissue after it, so a reader can find either.
- The twelve principles are set out in its chapter on the principles of animation. No page is cited, because nothing is quoted [B10].
- **Not checked against a copy.** No one here has the book's copyright page open. If a copy is to hand, its page settles the ISBN and the page count for good; nothing else in the entry is in doubt.

**The paper.**

> John Lasseter. "Principles of Traditional Animation Applied to 3D Computer Animation." *Computer Graphics* 21, no. 4 (July 1987): 35–44. Proceedings of SIGGRAPH '87, Anaheim, California. DOI 10.1145/37401.37407.

- Checked against ACM SIGGRAPH's history record for the paper, SIGGRAPH's education pages, which give "Computer Graphics, pp. 35-44, 21:4, July 1987 (SIGGRAPH 87)", a bibliographic database's entry carrying the DOI, and the paper's own first page, which gives the author at Pixar, San Rafael, California.
- It is cited because it is where the principles were first restated for computer animation, which is the kind of restating this work does. Nothing is taken from it either.

**The wording of the credit.** The Sources section opens with one paragraph in our own words: that Liven's laws of motion apply ideas about animation first set down by Thomas and Johnston and first applied to computer animation by Lasseter; that every statement of them here is Liven's own; and that neither the authors nor any studio or publisher is affiliated with Liven or endorses it. The About panel's line is "Laws of motion after the principles of animation named by Frank Thomas and Ollie Johnston in *Disney Animation: The Illusion of Life* (1981)." "Disney" appears in the title alone [B11].

---

## Open Questions {#open-questions}

- **Do the laws' numbers hold?** They were reasoned. Each arc's reel is where its own are judged, and the last arc's spike is where Neomod's `jaunt` is set.
- **Can `Upgrade` carry a move's old name?** [F11]. If a row cannot reach the keys a move is named by, the old names stay as aliases in the catalog.

---

## Non-goals {#non-goals}

- **Rigidity, viscosity or any new simulation.** As Materials left it.
- **A `jaunt` that changes in time.** It is fixed for the movie, as a material is.
- **Tooled.** The retired manner's preset is not retuned.
- **Sound.**
- **A principle as a key.** No movie writes `anticipation = …`. The laws are built into the moves, the behaviors and the dial.

---

## Exit {#exit}

**This brief has no arc.** It is the direction the five briefs in the table under Purpose are written from. Each carries one arc, in that order, each waiting on the one before.

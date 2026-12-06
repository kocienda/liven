<!-- tug-brief: f1c871b2 -->
# A cast member that holds another

**Purpose:** A cast member cannot be built from other cast members. So the individual is one file of 5,295 lines, the approved hand is written twice and ported between its copies by hand, and neither a hand nor a head can be drawn alone or used by another figure. This piece lets a member hold a member.

It is the fifth piece of `briefs/liven-engine-in-depth-brief.md`, cited here as the direction. It follows `briefs/liven-camera-and-sets-brief.md` and lands before `briefs/liven-skeleton-and-forms-brief.md`.

---

## Purpose {#purpose}

Asked on 2026-12-06 whether one cast member may hold another, "as its own arc before the skeleton", the user answered yes, after reading the trade-offs between one file as today, a member that holds a member, and a file that includes a file.

---

## Evidence {#evidence}

**[F01] It is refused today.** — `docs/liven.md`, line 1422: "A cast member's shape cannot carry `on`, `cast-member` or" (the sentence runs on). `notes/liven-method.md`, "Where the pieces do not join": "A member's shape cannot say `cast-member`... `take` and `refer` are for movies, and a `bingo/` folder shares definitions, not shapes." **(verified in the reference; the refusal's place in `CastMemberFile.swift` was not read)**

**[F02] Two members meet only in a movie, and at a price.** — The same section of the notes, tested there: a movie may put a sprite `in` a slot or a part of another sprite, and it follows that part. A head and two hands as sprites of their own would be three more uses of the whole individual for each person, each with all but one part hidden, and the individual cannot hide all but its head. **(read from the notes)**

**[F03] The hand is written twice.** — `briefs/liven-depth-y-up-brief.md` [F04]: `spikes/hand-in-depth/props/hand.toml`, 707 lines, and again for each side inside `spikes/target-frames/props/individual.toml`. Round 10 of `target-frames` was the port from one to the other, and the y-up piece rewrites both. **(verified by reading)**

**[F04] The parts share measures through one block.** — The individual's `bingo` block holds 64 measures and 18 words as `let`s (`notes/liven-method.md`, "The inventory"), and the hand reads the figure's skin, scale and seed from it with nothing handed over. **(read from the notes)**

**[F05] What the expansion does for a use.** — From `CLAUDE.md`'s account and the names in `Sources/LivenKit/CastMemberFile.swift`: `CastMembers.expand` makes a use's groups, accents and moves in the movie's own, with nothing added at run time; names are scoped `<use>/<id>` (`CastMembers.scoped`); a use's form is chosen by its drawn height through every group it is in (`CastMembers.outerScale`); uses that give the params an entry reads the same values share its work (`CastMembers.MadeKey`); a member's block is read once as a template with holes filled for each use; and `LoadMemory` keeps an entry's work by its member's text. **(names verified by a search; the code was not read through)**

---

## Decisions {#decisions}

**[B01] A member's part may name another member.** The user's decision, 2026-12-06. The held member is a use like any other, with its own params given by `with`, standing at the part's joint and following it.

**[B02] What is shared is handed down.** A held member reads nothing of its holder's block. The holder gives it what it needs as params, values or formulas of its own measures, so a hand takes its skin, its scale and its side from the figure that holds it. A member that can be held can therefore be drawn alone, with its defaults.

**[B03] The holder moves what it holds through its own words.** A pose, a gesture or a `[[go]]` on the figure may set a param of a member it holds, by the held use's name, as it sets its own today. A movie reaches a held member's parts and slots by a name scoped through both: `<use>/<held>/<id>`.

**[B04] Everything that works for a use works for a held use.** Forms by size, through every scale above it; draw order, with a held member a stack placed in its holder's; slots, so a thing held in a hand is still put `in` the hand; faces; the load's sharing of work between uses that read the same values, which two hands of one figure do; and the load's memory, kept by each member's own text, so an edit to the hand's file works out the hand alone.

**[B05] A loop is refused.** A member that holds itself, directly or through another, is refused when the movie is read, with the chain named.

**[B06] The hand is not taken out here.** This piece lands the means, proved on fixtures under `Tests/LivenKitTests/Fixtures/`. The approved hand leaves the individual once, when `briefs/liven-skeleton-and-forms-brief.md` puts it on the engine's joints.

**[B07] The checks.** A fixture figure that holds two uses of a fixture hand, with a pose that closes one and a thing in its slot: drawn equal to the same figure written as one file, by `liven looks`. A warm load equals a cold one and one worker equals many, with a held member in each test. `liven check` on the held member alone draws it. `./check-looks` with 0 differing. The reference and the assistant's instructions say how a member holds a member.

---

## Open Questions {#open-questions}

- **How a held use is written.** The same `cast-member` and `with` keys a movie's shape takes, on a part of the member, is the plain course. Whether a part can carry them, or a shape `in` the part does, is settled by reading how a part's table and a use's are read.
- **Whether a holder's formula may read a held member's joint.** An arm that follows what its hand grips would need it. The skeleton piece gives joints the engine knows; whether this piece needs any reading upward is settled by the fixture.
- **How deep.** A figure holds a hand; whether a hand may hold a ring that holds a stone is allowed by [B05]'s rule alone or held to a depth is the user's call if the first reading shows a cost.

---

## Non-goals {#non-goals}

- **A file that includes a file.** Considered and set aside: it gives separate files and nothing else, with one flat namespace and no work shared between two hands.
- **Splitting the individual.** [B06].
- **A member that holds a movie, or a set.** A set is `briefs/liven-camera-and-sets-brief.md`'s.

---

## Exit {#exit}

**An arc.** Its first steps, in order: read how a use and a part are read and settle how a held use is written; a held use expanded, with its names scoped and its params handed down; a pose and a `[[go]]` reaching a held use's params; forms, order, slots and faces across the nesting; the loop's refusal; the load's sharing and memory; the fixtures, the checks and the reference.

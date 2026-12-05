<!-- tug-brief: 306316c4 -->
# Four engine tools for rigs

**Purpose:** A rig built of formulas pays for the same work many times and cannot say which of its shapes is in front. Four small, general additions to the engine remove both limits, so a hand built from joints in depth can replace the flat one without slowing a movie's load.

---

## Purpose {#purpose}

The target frames spike (`spikes/target-frames/`) builds its people as one rigged cast member, `props/individual.toml`. The user's review of round 8, on the hand: "if we zoom in on hands and look at, say, a fist, it doesn't look at all like a fist yet", and asked for a proposal of "the elements that we need that we don't have". A prototype of a hand built in three dimensions drew a fist that reads, and found that it could only be built with tricks and at a cost the sheet cannot carry. The user's answer to the proposal, which named these four tools as its first step: "I want all this."

This brief is the engine half. The drawing half is `briefs/liven-individual-up-close-brief.md`, which waits on this one.

---

## Evidence {#evidence}

**[F01] A `let` is worked out again at every read.** `docs/liven.md`, "The bingo block": "A `let` is worked out where it is used". In round 8 the rig put 64 measures behind `let`s in the member's block; one of them, the shoulder's, is read 142 times in a use, and a use makes about 2,500 such reads. The prototype's first version cost 63 ms a hand; passing every value down as a function's argument, the only way to keep one, brought it to 25 ms. **(verified: the doc's sentence was read; the times were measured with `liven check` by the agents that built the rig and the prototype)**

**[F02] A member's block that reads a param is parsed again for each use.** Since round 8 (`019490b4`), a block holding a `$name` is filled for the use and read as that use's own program; uses whose filled text is the same share one (`ownPrograms` in `CastMembers.expand`, `Sources/LivenKit/CastMemberFile.swift`). Every distinct person therefore pays a whole parse. On the prototype's 39 KB member that was about 10 ms of the 25 ms a hand, about 0.4 ms for each KB, with no formula worked out. **(verified: the code was written in this session; the time was measured by the prototype's agent)**

**[F03] A hand built in depth costs 25 ms as things stand.** One hundred distinct hands check in 2.53 s; one hundred alike in 0.28 s, since a like use is shared. The sheet has about 310 figures of two hands and checks in 12.1 s, so the new hand would add about 11 s. The prototype's agent estimates about 3 ms a hand with [F01] and [F02] answered: the whole geometry worked out once takes 1.5 ms. **(the times are measured; the 3 ms is an estimate)**

**[F04] Draw order is the order of the file.** A shape's `index` exists, and sets where the shape stands in a stagger, never in the drawing (`docs/liven.md`, line 660 and "each"). The prototype faked depth with twelve slots that each choose which bone to draw by a number, and with the thumb and the palm each written twice, one copy turned off. It cannot order a thumb that is partly in front of the fingers and partly behind. **(verified by reading the docs and the prototype's member, `spikes/target-frames/reference/hand-prototype/props/hand3.toml`)**

**[F05] An `if` whose taken branch is a word works out the other branch too.** `Bingo.Context.sameKind` (`Sources/LivenKit/Bingo.swift`, about line 1087) is called with the branch not taken, to hold both branches to one kind. A number's or a point's `if` does not do this. Nested word `if`s made an early prototype run for minutes, and the randomizer chooses every drawn word by a chain of them. **(the call was read in the source; the slowness is the prototype agent's report, not reproduced here)**

**[F06] A shape that is off still pays for its values.** `hide` is a key of a shape and of a group, read as true or false (`Scene.swift`, `shapeKeys`, `groupKeys`). A rig turns a shape off by its opacity or by an empty outline, after every other value has been filled and worked out. The prototype made an off shape cost nothing by dividing by zero inside a function the kind check does not look into, which leans on two quirks. In round 9 each new word of the rig (a hat, a coat) cost every use its formulas, worn or not. **(verified for the key; the cost is the agents' report)**

**[F07] The round 8 merge is the code these tools touch.** `CastMembers.expand` keeps each entry's work by the params the entry names and shares it with a later use (`MadeKey`, `madeMemo`, `partMemo`, `poseMemo`), and the params a member's block reads count for every entry. `Scene.stillValues` keeps a `frame` formula that reads no time. **(verified: read and merged in this session)**

**[F08] The gates.** `just test` ran 3,138 tests with none failed after round 8's merge, and `./check-frames` printed `1149 frames, 0 differ`. The spike's twelve stills are the third check: `liven still spikes/target-frames/individual.liven --still <name>`. **(verified at round 8; not rerun since round 9, which changed no engine code)**

---

## Decisions {#decisions}

**[B01] Four tools, each small and general, each with its tests and its docs in the same change.** This is the spike's standing rule (settled point 12 of `notes/liven-method.md`: the engine is given a tool where the drawing needs one). None is a tool for hands: each is stated for any cast member or movie.

**[B02] A member's `bingo` block is parsed once a member, and a `let` is worked out once for a use.** The parse is the larger half of [F02] and the `let` is [F01]; together they are most of the hand's cost. A `let` may be kept only where its value cannot differ between two reads: it reads no `i`, no `n`, no `t`, no `pose`, no reader of another thing, and no moment, itself or through what it reads, which is the test `Bingo.Kept.still` already makes for a `frame` formula. A `let` that fails the test is worked out where it is used, as today, so `outer` in the fireworks example still gives each spark its own. What "a use" is for a movie's own block, which has no uses, is the whole movie.

**[B03] A shape takes a draw order worked out by a formula, sorted among the shapes of its own group.** It is a new key, since `index` already means something else ([F04]). The order is worked out when the movie is read, the tool the hand needs, because a hand's pose is fixed for a use today. Shapes that give no order keep the file's, and two that give the same keep the file's between them, so no existing movie moves.

**[B04] A word `if` works out only the branch it takes.** The check that both branches are one kind stays, made without working the other branch out. This is a repair of [F05], and the one tool of the four that should change no documented behavior.

**[B05] `hide` takes a formula, and a hidden shape is not worked out.** `hide = "= …"` is read first, and a shape or a group hidden when the movie is read has none of its other values filled or worked out, so a part of a rig that is off costs what it costs to ask. A `hide` that is plain true stays what it is today in the app, where the eye writes it: a thing hidden on the Stage and counted by the export.

**[B06] The checks are the tests, the frames and the spike's twelve stills.** `just test` green, and the twelve stills and the posted Shorts looking as they did. None of the four tools touches the painter, so while Core Graphics paints, `./check-frames` printing `1149 frames, 0 differ` and the stills coming out byte for byte are the quick way to see that; a tool that moves one is wrong or is changing a rule, and says which. Bytes are a signal here and not a gate, by the rule of 2026-12-04 (`CLAUDE.md`, and [B07] of `briefs/instant-frames-brief.md`): if the painter has changed under this arc by the time it runs, the stills are judged by eye.

**[B07] The cost is measured before and after, on two things.** `liven check spikes/target-frames/individual.liven` in the release build (12.1 s with 310 uses), and the prototype's hundred distinct hands (2.53 s), which is the case these tools are for. The aim is about 3 ms a hand ([F03]); what is reached is reported, not assumed.

**[B08] This arc runs beside `briefs/instant-frames-brief.md`, and yields to it where they meet.** They meet in two places. That brief's [B11] parses a `bingo` block once per distinct text and keeps a use's expansion across loads, which is the parse half of [B02] here by another key; whichever lands second builds on the first and does not add a second cache, and the kept `let` is this brief's alone. Its [B10] expands uses in parallel, so what [B02] keeps for a use is kept with that use and shared through no mutable state. Its first piece, change spans and rest poses, reads shapes after the load, so a shape hidden or reordered when the movie is read ([B03], [B05]) reaches it already so.

---

## Open Questions {#open-questions}

- **The name of the draw order's key.** `z`, `order` and `depth` were each used in conversation. It is a word in the language people write, so it is worth a moment, and it should read correctly on a flat movie, where there is no depth.
- **Whether the draw order may also be a `frame` key.** A hand that closes in time changes which finger is in front. Nothing asks for it yet, because a pose cannot set a param; if it is cheap to add it belongs here, and if not it belongs with that tool.
- **How a kept `let` meets the sharing of [F07].** Two uses that share an entry's work share the `let`s it read; a use that shares nothing keeps its own. Whether the kept values live with the use's program or with the entry's memo is for whoever reads the code to decide.

---

## Non-goals {#non-goals}

- **A pose or a `[[go]]` that sets a param.** Wanted since round 7 and designed in round 8; it needs a way to name a member's shapes by position and a move that carries a `limb`'s `width`. It is larger than these four and is its own brief.
- **Points in three dimensions, or a function that returns several values.** The prototype carried its view as three projected points and did without. Worth having, and not needed to land the hand.
- **A capsule shape whose union other shapes can clip to,** and `each` over a member's own parts. The prototype's fifth to seventh wishes; each would make the hand's file shorter and none changes what it can draw.
- **A list a formula can index by a number,** a way to tell a written param from a default, and a color's lightness. The randomizer's wishes from round 8, left for a later brief.
- **Any drawing.** The hand, the light and the likenesses are the other brief's.

---

## Exit {#exit}

**An arc.** The four tools are independent and can land in any order; the order that pays soonest is [B04], which is a repair, then [B02], which is most of the cost, then [B05], then [B03]. Each lands with its tests in `Tests/LivenKitTests/`, its paragraph in `docs/liven.md`, and a line in `CLAUDE.md`'s layout where what that says of `Bingo`, `CastMembers.expand` or the shape keys becomes incomplete. The arc ends with [B06]'s three gates and [B07]'s two measurements. The drawing brief opens when it has landed.

<!-- tug-brief: 5b95fcc9 -->
# Neomod's redraws: the 58 members with no way that reads

**Purpose:** The jaunt spike settled how a Neomod member is jaunty (one way, done well: an angle, a turn or a light that reads at 64 px) and counted the cast against it. 58 of the 160 have no way that reads, and they are the ones this work redraws.

This follows `briefs/liven-neomod-jaunt-brief.md`, whose spike under `spikes/drawing-manner/neomod/jaunt/` wrote the rules into `docs/neomod.md` and the count into the spike's `notes.md`.

---

## Purpose {#purpose}

The user, on 2026-11-28, after the first count: "Jauntiness can be delivered in one of three ways: angular cuts/lines/shapes/corners, rotation, neon. A cast member need only have *one* of these (if done well)." The rule is written; the cast does not yet follow it. Every person stands square with a lamp too small to see, most animals and several plants lose their lights at 64 px, and a handful of things, tech and signs stand upright and unlit. The user asked for the redraws to be briefed.

---

## Evidence {#evidence}

**[F01] 58 members are counted as redraws.** `spikes/drawing-manner/neomod/jaunt/notes.md`, "The count of the 160", judged on `liven sheet --style neomod --category <c>` at 160 px and 64 px: 17 people, 14 animals, 8 plants, 5 things, 7 tech and 4 signs, plus the `hammer`, `archive` and `face`, which the user's notes moved from pass to redraw. Each entry names what is missing. **(verified in the notes; the sheets the count was made on were not kept)**

- **People (17):** `adult`, `boy`, `bust`, `crowd`, `dude`, `elder`, `gal`, `gent`, `girl`, `grandma`, `grandpa`, `kid`, `lady`, `neighbor`, `neighbor-man`, `neighbor-woman`, `relative`.
- **Animals (14):** `butterfly`, `clownfish`, `crow`, `dog`, `duck`, `flamingo`, `frog`, `horse`, `hummingbird`, `rabbit`, `rooster`, `snake`, `turtle`, `wallaby`.
- **Plants (8):** `bush`, `fern`, `grass`, `leaf`, `pine`, `potted-plant`, `seaweed`, `sprout`.
- **Things (6):** `archive`, `building`, `cart`, `coffee`, `stopwatch`, `trash`.
- **Tech (8):** `brain`, `controller`, `database`, `hammer`, `headphones`, `memory-stick`, `printer`, `switch`.
- **Signs (5):** `check`, `face`, `moon`, `play`, `warning`.

**[F02] Seven of them already have a drawing the user chose.** The spike drew `horse-dash` (a navy saddle blanket with one pink tube), `stopwatch-jaunt` (upright, a turquoise lamp at the center and the red button lit), `cart-jaunt` (a red tub whose open top rises to the front over a level chassis), `play-jaunt` (a turquoise tube bent into the triangle on a navy board cut on a tilt), `check-jaunt` (the tube a third heavier), `dude-dash` (a turquoise pocket square) and `gal-dash` (a pink necklace), each answered by the user on the judging sheet. They live in `spikes/drawing-manner/neomod/jaunt/props/`, which nothing reads. **(verified in the notes and the folder)**

**[F03] The user left four notes for this round.** The `hammer` sized to match the `wrench`, its pair; the `archive` drawn as an off-angle view of a box, as the `crate` is; the `coffee`'s saucer redrawn; the `face` softened so its lit eyes and smile no longer read as a stare, its lamps staying its light. **(verified in the notes, "The user's notes for the tuning round")**

**[F04] A rigged member's light or turn costs its rig nothing.** `horse-dash` is the cast's horse with a blanket added in its `body` part, and `liven check` prints the same `rig:` line as the cast's horse, the contract row of `Tests/LivenKitTests/CastRigTests.swift`. Its walk strip shows the dash carried by the part. **(verified in the spike, `walk.liven`)**

**[F05] The composites draw their people from the people's own numbers.** `bust`, `crowd` and `desk-worker` each say in their header that the person's head is drawn from that person's file scaled about a stated point, so a change to a person's head is made again in each composite. `desk-worker` passes on its laptop's lamp; `bust` and `crowd` are redraws. **(verified in the files' headers)**

**[F06] The people's small form is a bust.** `docs/neomod.md`, "People and animals": a person's dash is drawn heavier in the small form so it reads at 48 and 24, and a person jaunty by a turn keeps the turn there. The spike showed `dude-dash`'s and `gal-dash`'s dashes reading at 64 on the bust. **(verified in the text and the notes)**

**[F07] No posted Short is drawn in Neomod.** The frame gate draws the Shorts in `tug`, so no Neomod file reaches `./check-frames`. `Examples/neomod.liven` draws the `clock`, `dog`, `lady`, `lock` and `robot`, two of them redraws. **(verified by reading the example; the gate's scenes not read one by one)**

---

## Decisions {#decisions}

**[B01] The list is the count's 58, and nothing else is redrawn.** The 102 that passed keep their files as they are, `house` among them, though `house-jaunt` was drawn: the cast's house passes on its lit window alone. A member the user names on a sheet during this work is added to the list; nothing is added on the drawer's own judgment.

**[B02] Each redraw gets one way, and a turn before a light.** By the rule in `docs/neomod.md`, "Jaunty: one way, done well": a living thing gets a turned part (a head cocked, a hat tipped, an ear or tail flicked, a stem leaning) unless it wears something a dash belongs on; a thing gets the angle in its top or a turn where it has no footing; a light is added only where it is the part the thing already has, on something dark of its own. The footing never turns, a round thing stays round, and no living thing is cut or faceted. Two ways only where the notes say both belong; never three.

**[B03] The spike's chosen drawings go into the cast.** The seven of [F02] replace their members in `Sources/LivenKit/Styles/neomod/props/`, renamed to the member and checked against its contract row. They are the user's answer already, so they are copied rather than drawn again. The spike's files stay where they are, as reference.

**[B04] The user's four notes are carried out as written** ([F03]): the hammer to the wrench's size, the archive an off-angle box like the crate, the coffee's saucer redrawn along with the way it lacks, and the face softened with its lamps kept.

**[B05] Every redraw keeps its contract.** Its params, parts, slots, poses and gestures, its row in `CastRigTests` unchanged, and the identity table's hair, garment, accessory and stance for a person. A dash goes on one part of the rig, never across two, so it moves with that part ([F04]).

**[B06] The way survives to the small form.** A member's small form is redrawn with it, the dash heavier or the turn kept, so the way reads at 48 and at 24. The rule of two forms holds: no form is added or removed, except that a member whose full form now holds shrunk to 48 px may lose its small form only if the user says so on the sizes sheet.

**[B07] The composites follow their people, and keep one way.** `bust` and `crowd` take their people's redrawn heads and garments and carry one way between them, as the manner says of a member built from people. `desk-worker` passes on its laptop's lamp and takes the adult's new head only where it adds no second way.

**[B08] The work is judged in batches by the user's eye.** Each batch is drawn with `liven sheet --style neomod` at 160 px and at 64 px, the redraws beside the members of their category that passed, and stops for the user before the next batch starts. A redraw passes when it has one way that reads at 64 and does not stand out from the members that passed. The batches, in order: people, since their busts and composites are the most work and the dash is already settled on two of them; animals and plants; then things, tech and signs.

**[B09] Neomod alone.** Tooled's and Default's members of the same names are not touched, and no rule of `docs/neomod.md` changes unless a batch's answer changes it, in which case the manner and its carried copy `manner.md` are changed in the same round.

**[B10] No posted Short's frame moves.** `./check-frames` prints `1149 frames, 0 differ` ([F07]), and `Examples/neomod.liven` is brought along if a redraw moves what it shows.

---

## Open Questions {#open-questions}

- **Whether the stopwatch keeps both its lights.** `stopwatch-jaunt` carries two dots because the user named both, which the later rule of one way would not allow. [B03] copies it as chosen; the user's eye on the things batch says whether one goes.
- **Which way each person takes.** A dash on something worn or a turn of the head or hat is the user's to judge person by person on the people batch; the dude and the gal are settled.

---

## Non-goals {#non-goals}

- **Redrawing the 102 that passed**, or bringing `house-jaunt` into the cast. The count passed them.
- **Cutting or faceting a living thing.** Turned down on the spike: `horse-topped` and `horse-faceted` stand as what was refused.
- **More neon.** The user, on the spike: "we don't need to overdo the neon." A light is never required.
- **Moving Default's or Tooled's casts away from Neomod's outlines.** The redraws make Neomod's own members differ where they change; nothing else is redrawn to make the styles unlike.
- **Removing the marks.** The tuning of which forms each member keeps across all three manners is its own work.

---

## Exit {#exit}

**An arc, `liven-neomod-redraws`.** It copies the seven chosen spike drawings into the cast first, then walks the three batches of [B08] in order, each drawn on sheets and stopped for the user's eye before the next, and redraws what the user picks out within its batch. It ends with every redraw's contract row unchanged, the engine's tests green, the spike's notes updated with what passed, and `./check-frames` printing `1149 frames, 0 differ`.

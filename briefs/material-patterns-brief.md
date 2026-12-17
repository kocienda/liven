<!-- tug-brief: 5aa6a3c5 -->
# Materials redrawn on computed patterns

**Purpose:** Once the engine computes material patterns (`briefs/material-patterns-engine-brief.md`), rebuild oak, marble and denim on it, from Neomod's caricature at 0 to a real end at 1 that truly reads as the material, and then the rest of the library, judged by looking in rounds of the spike `spikes/material-patterns/`.

---

## Purpose {#purpose}

The user, after round 2 of the spike: "In concept, I really do like the neomod reality caricature to real spectrum. But the real side needs to be more real in order for this to work really well." The order is engine work first, "and then we use that engine work to come back and redo the material."

This brief is the second half: the materials, redrawn on what brief A adds. It runs as a spike, because it is judged by looking. The user: "we'll run this as a spike, in order to look."

---

## Evidence {#evidence}

**[F01] Round 2 settled the fields, the dial table and the shapes to judge on.**
- **One field a material:** one log, one set of vein sheets and one weave cut every shape the material is made into.
- **The dial:** each number moves along its own curve, and the field and the seed never move.
- **The shapes:** a ball, a flat-sawn plank and a turned leg for oak; a ball, a tabletop slab and a column for marble; a ball and a hanging drape for denim, with the real twill on balls of 120, 60, 30 and 15 px.

The record is `spikes/material-patterns/notes.md`, "Round 2", and `props/`. **(verified, drawn)**

**[F02] The caricatures read; the real ends do not yet.**
- **The caricatures.** Oak's five clean rings and a dark knot, marble's three even veins and denim's bold pinstripe each read at once in Neomod's manner.
- **The real ends.** At 1 the user judged them progress but not enough, and the oak knot unconvincing.
- **Why.** Each fault at the real end is a limit of art over a mesh, not of the look (brief A, [F01]).

**(verified, drawn and reviewed by the user)**

**[F03] The library's other materials fall into the families brief A's kinds serve.** In `Sources/LivenKit/Styles/neomod/materials.toml`:
- **woods**, on `rings`: pine, birch, walnut, mahogany, ebony;
- **stones**, on `veins` and `cells`: granite, slate, sandstone, limestone;
- **cloths**, on `weave`, with anisotropy and sheen: cotton, linen, canvas, wool, felt, silk, satin, velvet, nylon;
- **leather and suede**, on `cells`;
- **the brushed metals**, on anisotropy alone;
- **lacquer, glaze and porcelain**, on `coat`.

**(verified, by listing)**

---

## Decisions {#decisions}

**[B01] The work is the spike's round 3 and on, not an arc.** `liven spike material-patterns --round` starts round 3. Each round is drawn, looked at and reviewed by the spike's procedure (`spikes/README.md`, the `/spike` skill). At its close, the material tables move into Neomod's `materials.toml` as ordinary work in the tree, with their looks, and the spike is closed with its findings.

**[B02] Oak, marble and denim come first, as material tables with no art.**
- **Their members.** Each round 2 member keeps its shapes and drops its Bingo-made art: the pattern is the material's.
- **What a table holds.** Each material's caricature end is in its main table and its real end in `[material.<name>.real]` (brief A, [B08]).
- **Where they are judged.** On round 2's shapes at 0, 0.25, 0.5, 0.75 and 1.

**[B03] The real end is matched against real reference, not memory.**
- **The board.** Round 3 starts with a reference board of each material, fetched through `just collage` alone (`parts/tools.md`, "Photographs and the web"): flat-sawn and quartersawn oak with knots, polished Carrara marble, raw and worn denim.
- **What it is for.** Looking and measuring: ring spacing, latewood share, pore length, vein widths, the twill's pitch and angle, and the colors.
- **Where it stays.** It is kept in `scratch/` or the spike's ignored `reference/`, and nothing is copied into the tree.

**[B04] What counts as real at 1, and as Neomod at 0.**
- **At 1:** each shape read cold, with no caption, as the material itself, judged beside the board.
- **At 0:** clean Neomod caricature, as round 2's caricatures were.
- **Between:** a blend at every stop, never two pictures laid over each other.
- **Neomod's default, 0.3:** checked to read well as the library's own setting, since it is what a movie gets unless it says otherwise.

**[B05] Then the rest of the library, by family, through `like` ([F03]).** Each family's head material carries its kind and general numbers, and each member writes only what makes it that wood, stone or cloth. Each family is drawn on the shapes it is made into, in rounds of its own, after the three are approved.

---

## Open Questions {#open-questions}

- **Which shapes each later family is judged on.** For example, a folded cloth for silk, or a brushed panel for metals. Settled at each family's first round.
- **What the engine still lacks.** Any fault the rounds find that brief A's engine cannot draw is listed under the spike's Faked, as rounds 1 and 2 did, for a later engine brief.

---

## Non-goals {#non-goals}

- **Engine work.** That is brief A. A gap found here is recorded and is not fixed inside the spike.
- **Brick courses, subsurface, a tone curve and image textures.** Brief A leaves them out, and so does this.

---

## Exit {#exit}

**A design spike: rounds 3 and on of `spikes/material-patterns/`**, opened once `material-patterns-engine` has landed and the user has seen it. Round 3 covers the reference board and oak, marble and denim; later rounds take the families of [B05]. It closes by moving the approved tables into `Sources/LivenKit/Styles/neomod/materials.toml`, with their looks.

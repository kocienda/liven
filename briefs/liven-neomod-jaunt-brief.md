<!-- tug-brief: a1a00e39 -->
# Neomod is jaunty throughout: tilts and angles, neon and lights, on every member

**Purpose:** Neomod's first members are tilted slabs with neon tubes and lamps, and the user loves them. Its later members, most of the cast, are flat illustrations with a small lamp added, and about half their outlines are Default's. The style's own character has to reach every member, and nobody yet knows what that looks like on a horse.

This is the second of three briefs written from the assessment of the cast on 2026-11-28, after `briefs/liven-cast-sheet-brief.md`, whose sheet command this one's drawings are judged on.

---

## Purpose {#purpose}

The user, on 2026-11-28, told that two of the three styles had drifted toward one drawing in three paints: "Can't be this! I really do *love* the tilted slabs with neon and lamps. We need to figure out how to apply this neomod-specific *jauntiness* throughout the style."

And: "We need a spike for this. I believe that neomod ←→ jauntiness, which I define as tilts & angles plus neon & lights."

---

## Evidence {#evidence}

**[F01] Neomod has two manners in it.** Its signs and first members, `check`, `cross`, `plus`, `question`, `heart`, `link`, `star`, `shield`, `braces`, `clock`, `document`, `folder`, `arrow`, `chat`, are bodies cut on a tilt with a tube of light or a lamp and its halo. Its people, animals and plants, and most of its later things, the `house`, `stopwatch`, `cart`, `coffee`, `hourglass`, are flat upright illustrations with a lamp a few pixels across. **(verified by eye on sheets of all 160, `/tmp/castaudit/neomod-0.png` to `neomod-3.png`)**

**[F02] Half of Neomod's outlines are Default's.** Of Default's 957 distinct path outlines, 480 are in Neomod's files to the character; 398 of Neomod's 892 are in Tooled's. The animals and plants have one silhouette in all three styles. **(verified by comparing the `d` values of the three `props/` folders)**

**[F03] The manner already says nothing is a rectangle.** `docs/neomod.md`, rule 2: "A body is cut on a tilt... Nothing that could be a rectangle is one. Round things stay round." And under "Sizes": "The tilt of a body survives to 24 px and is kept: it is what still says Neomod when nothing else is left." The later batches did not hold to it: the `house`, `building`, `card` and `battery` stand square or nearly. **(verified in the text and on the sheets)**

**[F04] Eight of the twenty signs are not lit legends.** The manner says "Signs are lit legends", a tube of light bent into the sign on a navy board cut on a tilt. Twelve are. The `flame`, `moon`, `music-note`, `pin`, `play`, `warning`, `bolt` and `sun` are flat enamel shapes, some with a lamp. **(verified on `/tmp/castaudit/neomod-2.png`)**

**[F05] Many lamps cannot be seen.** On the people the lit part is a button or a bead; on the plants a dot at a leaf's tip. At the 160 px the sheets were drawn at, several are a few pixels across, and at 64 they are gone. The manner's rule for a person holds the lamp "no larger than the head's eye". **(verified on the sheets)**

**[F06] The manner has no rule for tilting a thing with no straight edge.** Rule 2 keeps round things round and speaks of sheets, plates and boards. For a person it says a garment is "cut on a slight tilt"; for an animal and a plant it gives enamel masses and the hard shadow, and no tilt. **(verified in `docs/neomod.md`, "People and animals" and the plants' paragraphs)**

**[F07] The user's definition is two things.** Tilts and angles; neon and lights. Both are in the manner's rules 2 and 4 already, so this is a matter of reach and strength, not of a new idea. **(the user's words, above)**

**[F08] Neomod's ground changed under the cast.** `9fb3f8d` made the deep teal the first ground and the slate the second. A light reads only against something darker than it (rule 5), so what a lamp sits on may want another look on the new ground. Not checked member by member.

---

## Decisions {#decisions}

**[B01] Neomod is jaunty: tilts and angles, neon and lights, and every member has both.** The user's definition. A member with neither is not finished, whatever else it gets right.

**[B02] The tilted slabs, the tubes and the lamps the first members have are kept as the standard.** They are what the user loves, and every other member is brought to them, not they to the rest.

**[B03] A thing with a straight edge is cut on a tilt, with no exception.** Rule 2 as written, enforced: a house, a building, a card, a battery, a book and a window each have a top edge that falls or rises and sides that lean ([F03]).

**[B04] Every sign is a lit legend.** The eight of [F04] are redrawn as tubes of light on a tilted navy board, or as a lit shape where the sign is itself a light, a sun, a flame, a bolt, a moon. Which of the eight is which is seen in the spike.

**[B05] A member's light reads at 64 px.** A lamp too small to see is not a light. The rule that a person's lamp is no larger than its eye is looked at again in the spike, since it is the cause on the people ([F05]).

**[B06] How a living thing is jaunty is settled by a spike, from three candidates.** A horse, an owl, a tree and a person have no rectangle to tilt ([F06]). The candidates:

- **Leaning.** The whole figure stands on a lean, on or against a tilted plate of its own, as a sign stands on its board.
- **Faceted.** The silhouette is cut into straight angled edges, as the cut-paper animals of the period are: a horse's back one line, its neck another.
- **Traced.** The figure stays as it is and a tube of light traces the one feature that names it: a mane, a wing's edge, a crown.

One candidate, or two used together, is chosen by the user's eye. They are not exclusive.

**[B07] The spike draws twelve members.** Four living things, the `horse`, `owl`, `tree` and `sunflower`, each in all three candidates. Two people, the `dude` and the `gal`, each in the candidates that suit a person. Three flat things, the `house`, `stopwatch` and `cart`, cut on a tilt and lit by [B03] and [B05]. Three signs, `play`, `pin` and `bolt`, as lit legends by [B04]. Each at full size, and at 64 px to test its light.

**[B08] They are judged on a sheet beside the members that already have it.** The twelve stand with the `check`, `clock`, `document`, `folder`, `chat` and `heart`, drawn by `liven sheet` (`briefs/liven-cast-sheet-brief.md`, [B01]), and read as one set or they have not passed.

**[B09] The spike is drawn under `spikes/`, and changes no cast member.** The twelve are prop files beside the spike's own scenes, in `spikes/drawing-manner/neomod/`, as the manner's first sheets were. The cast is redrawn afterward, in the tuning round, from rules the user has seen.

**[B10] The spike ends in rules and a count.** What the user chooses is written into `docs/neomod.md` and its carried copy as rules a batch can follow, with the spike's drawings named as the examples. And every one of the 160 is marked as passing or needing a redraw by those rules, so the tuning round knows its size.

**[B11] The rig does not move.** A member redrawn later keeps its contract row in `CastRigTests`. A candidate that cannot be rigged, a facet that will not bend at a knee, a traced tube that will not follow a wing, is found in the spike: one of the twelve, the `horse`, is drawn with its rig and its `walk` in the candidate chosen, shown as a strip, before the rules are written.

**[B12] A member's identity across the styles holds.** A person keeps the hair, the garment, the accessory and the stance of the table in `briefs/liven-rigged-cast-brief.md`, [B18]; an animal rests in the pose that names it. Jauntiness changes how it is cut and lit, not who or what it is.

---

## Open Questions {#open-questions}

- **Which candidate, for living things.** Prose cannot settle it; the spike's sheet does ([B06]).
- **Whether one answer serves people, animals and plants.** A lean may suit a person and facets an animal. The spike draws each kind in each candidate so the user can choose by kind.
- **Whether a tilt and a gait fight.** A horse on a lean that walks may read as falling. The strip of [B11] shows it.
- **What every lamp sits on, on the teal ground** ([F08]). Seen on the spike's sheet, which is drawn on the ground as it now is.

---

## Non-goals {#non-goals}

- **Redrawing the cast.** The spike draws twelve and counts the rest ([B09], [B10]).
- **A new palette.** The enamels and the lights are as `docs/neomod.md` has them.
- **Changing Tooled or Default.** Default is `briefs/liven-default-one-manner-brief.md`.
- **A tilt applied as a transform to a finished drawing.** A skew of the whole member leans its lamps, its text and its shadow with it, and the shadow falls straight down by rule 3. A body is drawn cut on its tilt.

---

## Exit {#exit}

**A design spike, as the arc `liven-neomod-jaunt`**, opened after `liven-cast-sheet` has landed. It reads `docs/neomod.md` and the members named in [B02]; draws the twelve of [B07] under `spikes/drawing-manner/neomod/`, the living things in their candidates; shows them on a sheet beside the standard ([B08]) and stops for the user's choice; draws the `horse` rigged in the choice and shows its walk ([B11]); then writes the rules into `docs/neomod.md` and its carried copy and the count of the 160 into the spike's notes ([B10]). No cast file changes, so `./check-frames` prints `1149 frames, 0 differ` without effort. It can run beside `liven-default-one-manner`.

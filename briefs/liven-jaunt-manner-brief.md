<!-- tug-brief: 383adf8d -->
# Jaunt 5: Neomod moves jauntily

**Purpose:** After four arcs the engine can move a thing jauntily and nothing does: Neomod's dial is still at 0, the assistant has not been told the laws, and the app has no field for any of it. This arc turns it on, and turns it on low. It sets Neomod's `jaunt` and what its things carry by default, brings the cast's shared gestures up to the laws, tells both connections how to animate by them, and puts the dial in the app, all under one rule: a little goes a long way.

---

## Purpose {#purpose}

This is the last of five arcs of `briefs/liven-jaunt-brief.md`. It is the one where pictures change on purpose. The user, of tuning: "We need to be able to tune how much exaggeration and jauntiness any object has, and perhaps a default for any given scene/movie." Of the worry that defaults change looks: "Nothing worries me here." And of the whole: "document everything here wonderfully so the engine can make proper use of all this richness."

After the first four arcs had landed, the user watched their reels and said the effect was overdone: "the jauntiness effect has been *overdone*. The needs here are *subtle*. A little goes a long way. It is not necessary to have every wobble like jelly just because it can. To the contrary, these movements should just be sparing and tasteful in the application of this feature. … Dial the knob sparingly." That is the governing direction of this arc, and [B00] states it as a rule every decision below is held to.

---

## Evidence {#evidence}

The direction brief's [F05], [F09] and [F10] are this arc's ground. Its own:

**[F01] Neomod's `style.toml` writes no `[motion]`.** The table exists in the style and holds five times and turns (`Sources/LivenKit/Style.swift`, line 545). **(verified)**

**[F02] The cast's gestures are few and shared.** Counted over `neomod/props/`: `shake` on 77 members, `nod` on 36, `blink` on 35, `wave` on 17, `walk` on about 25 in a dozen gaits, `pulse` on 8, `flap` on 6, `take` on 5, and a handful of others. A gesture is accents on parts, each "what an accent takes". The gaits were "judged as a strip of frames rather than as a file". **(counts verified; no gesture was judged against the laws)**

**[F03] Both connections are told how to write a movie from one place.** The instructions end with `docs/liven.md` from "The three layers" to "The app", the manner's `manner.md` before "Known gaps in the engine", and what `liven shapes`, `curves` and `moves` print. `ClaudeCode.pacing` is the one paragraph about timing. **(from `CLAUDE.md`; `pacing` verified)**

**[F04] Looks are stills.** `Looks/looks.toml` draws each example at a time. A look taken while a thing is mid-move changes when its move does; one taken at rest does not. **(from `CLAUDE.md`; which looks are mid-move was not counted)**

**[F05] Spikes are how a look is settled.** `spikes/README.md` holds the rules: one question, rounds, an index sheet a round. **(from `CLAUDE.md`)**

**[F06] The four reels show the laws at full measure, and that reads as too much.** `reels/jaunt-dial.liven`, `jaunt-strike.liven`, `jaunt-behaviors.liven` and `jaunt-moves.liven` were drawn to make each law visible, mostly at `jaunt` 1 and up to 2, on soft materials, every thing on screen moving at once. The user's verdict on them is above. They are demonstrations of what the engine can do, not a guide to how much of it a movie should use. **(the user's review, 2026-12-08)**

---

## Decisions {#decisions}

### Restraint

**[B00] Jauntiness is a seasoning, never the dish.** Every setting, default, gesture, instruction and example this arc lands is held to it:

- **A little goes a long way.** The right amount is the least at which the motion reads as alive. Past that, more is worse: a wobble that is seen as a wobble has already gone too far.
- **Not every thing, not every move.** In a scene, most things move plainly. The jaunty touch goes to the one thing the eye should be on, at the moment that matters, and the rest is still.
- **Not jelly because it can be.** A soft material gives because it is soft, not because the engine can show it. A person, a phone and a cart do not ring after they land. Squash, stretch and ring are kept for what is truly soft or truly struck hard.
- **Lean on the laws that deform nothing.** Timing, a short wind-up, an arc and a clean settle carry most of the life. The deforming laws are the last and smallest touch.
- **When in doubt, less.** Where a setting is between two values, the lower is taken.

### Neomod's settings

**[B01] Neomod's `jaunt` is set by a spike, from below.** `spikes/jaunt-neomod/` asks one question: what is the least `jaunt` at which Neomod's hardware reads as lively and its living things as alive, with nothing reading as rubber or jelly? Each round draws the same six of the cast (a lock, a cart, a phone, a person, a dog, a tree) through the same six moves at several settings, a strip each, and each strip also as a short movie, since restraint is judged in motion. Round 1's settings are 0, 0.15, 0.25, 0.4 and 0.6; nothing at or above 1 is drawn unless the user asks. The user chooses, and the arc expects the answer well below 1. Every move the spike draws already carries the trimmed carriage of [B14] at the lowered amounts of [B15], so Neomod's `jaunt` is chosen on what a movie will really show, not on the full-measure reels.

**[B02] A style says what its things carry.** `[motion] carriage` is a list of carriage behaviors every thing in that style takes while a named move moves it, with nothing written on the thing. A thing's own `carriage = […]`, on a shape, a group or a use, replaces every carriage behavior that thing would take, what a catalog move brings as well as the style's default, and `carriage = []` takes every carriage behavior off it, whatever move carries it. A move's carriage, the style's and the thing's own resolve in that order, the nearest winning: a thing that writes none takes its move's and its style's together, the style's use of a behavior winning where both bring it, and a thing that writes one takes that list alone. A test holds that `carriage = []` on a thing that enters by `hop-in` draws as the plain move. It applies only while a move of the catalog runs, so a thing moved by hand-written acts is untouched, and nothing at rest stirs. Neomod's starts empty, and the spike decides whether anything goes in it: `settle` alone is the first candidate, and `lean` the second, each at the style's low `jaunt`. `stretch` and `trail` are never a default [B00].

**[B03] The spike may move a material's `give` and `ring`, and only down.** Materials set the thirteen by reasoning and looked at them bouncing. Here they are looked at moving, where a give that read well in a bounce may read as jelly in an everyday move. A number the spike changes is changed in the style and said in the report. Bounces already settled on the Materials and Motion reels are kept as they look: a change to `give` or `ring` that moves those reels is shown on them before it is accepted.

**[B04] `tug` and every other style stay at 0,** and write no `carriage`.

### The moves and behaviors, trimmed

**[B14] A built-in move's carriage is the least that makes the move read, never a showcase.** Several moves bring carriage whatever the style says: `hop-in` brings `stretch` at 0.5, `settle` and `trail`, and `dart-in` brings `stretch`, `settle` and `trail`. That is the overdone look on the reels [F06]. Every built-in move's carriage list is gone through: `stretch` and `trail` come out of all of them; `settle` stays, and `roll` or `face` where the move needs it (a rolled thing turns, a dart faces its way), each at a low amount. The rule is written into `docs/motion.md`. At `jaunt` 0 every move is still the plain move, which the existing test holds.

**[B15] A carriage behavior's default strength is lowered.** Each carriage behavior's `amount` defaults to 1, which is its law's full number. Each default is settled on the spike's sheets at Neomod's chosen `jaunt`, aiming for felt, not seen, and the numbers settled are written into `docs/motion.md` and the report.

**[B16] What the trim changes is reported and shown.** The report lists each move whose carriage changed, with its old list and its new, and each default amount settled. Any built-in reel or example that changes because of the trim is shown as a sheet before its look is accepted.

### The cast

**[B05] The shared gestures are rebuilt to the laws:** `shake`, `nod`, `blink`, `wave`, `pulse` and `take`. Each keeps its name, its parts and its contract, and gains only what it lacks of wind, overlap along its parts and settle, scaled by `jaunt`, so at 0 it is the gesture it was. At Neomod's setting the change is one a viewer feels rather than sees: a nod a little less mechanical, not a nod that bounces. One definition serves every member that has it, where the members' rigs allow.

**[B06] The gaits and the rest are audited and changed only where one fails a test.** Each of `walk`, `flap`, `sway`, `grow`, `land`, `flicker`, `ring`, `wag` and `type` is drawn as a strip and held to intent, weight and settle. The arc reports which pass as they are. A gait that passes is not touched: they were settled by eye once already [F02]. A gait that fails gets the smallest change that passes.

### The assistant

**[B07] Both connections are told how to animate, in the same words.** A new instruction, `moving`, says: the three tests; how to choose a move, by what the thing is doing and how that kind of thing moves; that a thing's material and the dial do the rest and are not to be imitated by hand; when to reach for a behavior; and the laws that are the author's own to keep, staging and which of pose to pose or straight ahead to use. It names `docs/motion.md` as the whole of it. `pacing` keeps its paragraph [F03]. It opens with restraint, in [B00]'s terms: leave the dial where the style sets it; give a thing its own `jaunt` only to make one thing the eye should follow a little livelier, and then by a little; never raise a movie's `jaunt` to make it feel more alive; put no behavior on a thing for life's sake alone; and keep `stretch`, `trail` and the life behaviors for a thing whose whole point is that motion.

**[B08] `liven check` notes crowded staging.** Where three or more things land within 0.1 s of one another, a note names them and the moment. It fails nothing.

### The app

**[B09] The dial is in the Property Inspector at all three places.** A Jaunt field on a sprite and a shape in the Arrange pane beside Material, a movie's in the Document pane, and a style's in the Style section, each one edit, each showing the value it would take from above when it writes none. The field is a number from 0 to 2 with a slider whose travel is weighted toward the low end, so the first half of its travel covers 0 to 0.5.

### The examples and looks

**[B10] The examples in Neomod change, and their looks are accepted once.** At Neomod's low setting most should change little or not at all; a look that changes a lot is a sign the setting is too high. Each look that changes is shown to the user as a sheet from `liven looks --sheets`, reference beside now, before it is accepted [F04]. An example whose point is something else and which reads worse is given `jaunt = 0`, and the report says which.

**[B11] `Examples/jaunt.liven` is the worked example:** a short movie that uses a move of each way, a carriage behavior, a go along a rig and the dial on one thing, with comments that say which law each serves. It is written at Neomod's own setting and shows restraint as the default: one thing given a little more, the rest plain.

### The reel

**[B12] The reel is `reels/jaunt.liven`, the same twenty-second movie twice.** A small scene of the built-in cast: a cart rolls in, a person hops in and waves, a document is tossed onto a table, a lock's shackle lifts, a lamp comes on, and all leave. First at `jaunt` 0, then at Neomod's. The two should look close: the second reads as more alive without anything in it reading as an effect. Then two short passages: the hardware alone and the living things alone, each at 0 and at Neomod's. There is no passage that turns the dial to 2; the earlier reels showed the top of the range [F06], and this one shows where a movie lives.

One frame of the second run is the look `reel-jaunt`.

**[B13] The four earlier reels are redrawn at Neomod's setting.** `reels/jaunt-dial.liven`, `jaunt-strike.liven`, `jaunt-behaviors.liven` and `jaunt-moves.liven` each show their passages first at Neomod's own setting, and then keep the passages they have now as a second half, labeled "at full measure" [F06]. So each reel shows taste first and range after. The user, asked whether to redraw them: "yes. redo them." (2026-12-08)

---

## Open Questions {#open-questions}

- **Should a style carry anything by default at all?** [B02]. `settle` alone, `settle` and `lean`, or nothing. The spike's rounds try each at the chosen `jaunt`, and nothing is the answer unless a carriage is plainly better.

- **Can one gesture's definition serve 77 members?** [B05]. `shake` is written in each file. If a gesture cannot be shared, the arc changes the files by a rule and a test holds them to it.
- **Do any tests measure a Neomod movie mid-move?** The skeleton and mesh fixtures draw in Neomod. If a measured number moves, the fixture's movie writes `jaunt = 0`; a fixture marked never to be edited is not one of them, and if one is, the arc stops and says so.

---

## Non-goals {#non-goals}

- **Tooled, and any style but Neomod.**
- **New moves, behaviors or laws.** What four arcs landed is what is tuned.
- **Posted Shorts.** They draw in `tug` at 0 and are not touched.
- **A motion editor.** The app gets three fields and the grid in Add Act, which arc 4 gave it.

---

## Exit {#exit}

**An arc, `liven-jaunt-manner`,** opened after `liven-jaunt-moves` has landed. Its work in the order it would land:

1. `[motion] carriage` and a thing's own, which replaces a move's as well [B02], and the built-in moves' carriage trimmed [B14], [B16].
2. The spike, its rounds shown to the user, and Neomod's `jaunt`, `carriage` and any material it moved [B01], [B03], and each carriage behavior's default amount [B15].
3. The shared gestures and the audit of the rest [B05], [B06].
4. The `moving` instruction in both connections and `check`'s note [B07], [B08].
5. The inspector's three fields [B09].
6. The examples, the changed looks shown and accepted, and `Examples/jaunt.liven` [B10], [B11].
7. The reel and its look [B12], and the four earlier reels redrawn [B13].
8. The documents: `docs/motion.md` finished, with nothing in it marked as not yet landed and a section on restraint, [B00] in its own words, placed before the laws so it is read first; `docs/neomod.md`'s "Rigging and motion" on its `jaunt`, its carriage and how its hardware and its living things each move; `manner.md` held equal; `docs/liven.md`; and `CLAUDE.md`'s layout.

It ends by rendering the reel with `just reel jaunt` and reporting `reels/out/jaunt.mp4` and `reels/out/jaunt.png`, with one sentence a passage on what to look at, the numbers Neomod settled at and the lower settings that were judged and passed over, each move whose carriage changed with its old list and its new, each carriage behavior's default amount, which gestures changed and which passed as they were, which examples were set to 0, and how each open question settled.
